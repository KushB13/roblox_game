// The rooftop: skyline, sky, rain, fog, wet reflective floor and the breakable props.
import * as THREE from 'three';
import { G, V3, TAU, ARENA_R, clamp, rand, pick, flatDist, segDist, run } from './core.js';
import { uTime } from './fx.js';
import { box, cyl, lathe, torus, plate, place, merge, octa } from './rig.js';

const FOG = new THREE.Color('#0a1626');
const NEON = ['#ff2f7e', '#21e0ff', '#ffb03a', '#8a4dff', '#3dffb0'].map((c) => new THREE.Color(c));

/** Tiling smooth noise in one small texture: far cheaper on phones than working it out per pixel. */
function noiseTexture(n = 256) {
  const d = new Uint8Array(n * n * 4), lat = (f) => { const a = new Float32Array(f * f).map(() => Math.random()); return (x, y) => {
    const gx = (x / n) * f, gy = (y / n) * f, ix = gx | 0, iy = gy | 0, u = gx - ix, w = gy - iy, su = u * u * (3 - 2 * u), sw = w * w * (3 - 2 * w), at = (p, q) => a[(q % f) * f + (p % f)];
    return (at(ix, iy) * (1 - su) + at(ix + 1, iy) * su) * (1 - sw) + (at(ix, iy + 1) * (1 - su) + at(ix + 1, iy + 1) * su) * sw; }; };
  const layers = [4, 8, 16, 32, 64].map(lat), other = [8, 16, 32].map(lat);
  for (let y = 0; y < n; y++) for (let x = 0; x < n; x++) {
    let s = 0, a = 0.5; for (const l of layers) { s += l(x, y) * a; a *= 0.5; }
    let t = 0; a = 0.57; for (const l of other) { t += l(x, y) * a; a *= 0.5; }
    d.set([s * 255, t * 255, Math.random() * 255, 255], (y * n + x) * 4);
  }
  const tx = new THREE.DataTexture(d, n, n); tx.wrapS = tx.wrapT = THREE.RepeatWrapping; tx.magFilter = THREE.LinearFilter;
  tx.minFilter = THREE.LinearMipmapLinearFilter; tx.generateMipmaps = true; tx.needsUpdate = true; return tx;
}

export class World {
  constructor(scene, renderer) {
    this.scene = scene; this.renderer = renderer;
    this.noise = noiseTexture();
    this.uFlash = { value: 0 }; this.uMood = { value: new THREE.Color('#1d6f8f') };
    scene.fog = new THREE.FogExp2(FOG, 0.0125); scene.background = FOG;
    this.buildEnv(); this.buildLights(); this.buildSky(); this.buildSkyline(); this.buildFloor(); this.buildRoof(); this.buildRain(); this.buildMist();
    this.props = []; this.nextBolt = 9;
    this.resetProps();
  }

  buildEnv() {
    const s = new THREE.Scene(), put = (c, p, sz, k) => { const m = new THREE.Mesh(box(...sz), new THREE.MeshBasicMaterial({ color: new THREE.Color(c).multiplyScalar(k) })); m.position.set(...p); m.lookAt(0, 0, 0); s.add(m); };
    s.background = new THREE.Color('#0a1424');
    put('#9fc4ff', [0, 14, 4], [10, 10, 0.2], 3); put('#ff2f7e', [-14, 3, -4], [7, 9, 0.2], 4); put('#21e0ff', [14, 3, 4], [7, 9, 0.2], 4);
    put('#ffb35a', [2, 2, 15], [6, 4, 0.2], 3); put('#4a5cff', [0, 4, -15], [14, 5, 0.2], 2); put('#05080e', [0, -8, 0], [30, 30, 0.2], 1);
    const pm = new THREE.PMREMGenerator(this.renderer); this.scene.environment = pm.fromScene(s, 0.04).texture; this.scene.environmentIntensity = 0.75; pm.dispose();
  }

  buildLights() {
    const moon = new THREE.DirectionalLight('#a9c6ff', 1.5); moon.position.set(-14, 26, 12); moon.castShadow = true;
    moon.shadow.mapSize.set(1536, 1536); const c = moon.shadow.camera; c.left = c.bottom = -25; c.right = c.top = 25; c.near = 4; c.far = 64; moon.shadow.bias = -0.0008; moon.shadow.normalBias = 0.03; moon.shadow.radius = 3;
    this.rim = new THREE.DirectionalLight('#9fdcff', 3.2);
    const a = new THREE.PointLight('#ff2f7e', 190, 40, 1.8), b = new THREE.PointLight('#21cfff', 190, 40, 1.8); a.position.set(-21, 7, -13); b.position.set(21, 7, 12);
    this.neonA = a; this.neonB = b; this.moon = moon;
    this.scene.add(moon, moon.target, this.rim, this.rim.target, a, b, new THREE.HemisphereLight('#4a76b0', '#1a1222', 0.8));
  }

  buildSky() {
    const m = new THREE.ShaderMaterial({ side: THREE.BackSide, depthWrite: false, fog: false, uniforms: { uT: uTime, uN: { value: this.noise }, uFlash: this.uFlash, uMood: this.uMood },
      vertexShader: 'varying vec3 vD;void main(){vD=position;gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);}',
      fragmentShader: /* glsl */`uniform float uT,uFlash;uniform sampler2D uN;uniform vec3 uMood;varying vec3 vD;
      void main(){vec3 d=normalize(vD);float y=d.y;vec3 c=mix(vec3(.03,.075,.13),vec3(.006,.012,.03),smoothstep(-.05,.6,y));
        c+=uMood*.34*exp(-max(0.,y+.03)*6.5);c+=vec3(.55,.09,.27)*.34*exp(-max(0.,y+.02)*9.)*(.5+.5*sin(atan(d.x,d.z)*2.+1.));
        vec2 q=d.xz/(abs(y)+.22);float n=texture2D(uN,q*.09+uT*.004).r,n2=texture2D(uN,q*.22-uT*.007).r;float cl=smoothstep(.42,.72,n*.65+n2*.4)*smoothstep(-.02,.22,y);
        vec3 md=normalize(vec3(-.5,.62,-.62));float mo=dot(d,md);
        c+=vec3(.75,.86,1.)*(smoothstep(.9966,.9972,mo)*1.5*(.75+.4*n2)+pow(max(0.,mo),90.)*.35+pow(max(0.,mo),9.)*.07);
        c=mix(c,vec3(.055,.085,.14)+uMood*.1+vec3(.5,.6,.8)*pow(max(0.,mo),12.)*.35,cl*.8);
        c+=vec3(.6,.72,1.)*uFlash*(cl*1.2+.12);
        float st=step(.9975,fract(sin(dot(floor(d.xz/(y+.3)*130.),vec2(12.98,78.23)))*43758.5));c+=st*(1.-cl)*smoothstep(.15,.5,y)*.5;
        gl_FragColor=vec4(c,1.);}` });
    const s = new THREE.Mesh(new THREE.SphereGeometry(300, 32, 20), m); s.renderOrder = -10; s.frustumCulled = false; this.scene.add(s); this.sky = s;
  }

  buildSkyline() {
    const n = 170, g = new THREE.BoxGeometry(1, 1, 1); g.translate(0, -0.5, 0);
    const mat = new THREE.ShaderMaterial({ uniforms: { uT: uTime, uFog: { value: FOG }, uMood: this.uMood, uFlash: this.uFlash },
      vertexShader: /* glsl */`attribute vec4 iS;attribute vec3 iC;varying vec3 vW,vL;flat varying vec3 vNn,vC,vD;flat varying vec4 vS;
      void main(){vS=iS;vC=iC;vec4 w=modelMatrix*instanceMatrix*vec4(position,1.);vW=w.xyz;vNn=normal;vL=position;vD=vec3(length(instanceMatrix[0].xyz),length(instanceMatrix[1].xyz),length(instanceMatrix[2].xyz));gl_Position=projectionMatrix*viewMatrix*w;}`,
      fragmentShader: /* glsl */`uniform float uT,uFlash;uniform vec3 uFog,uMood;varying vec3 vW,vL;flat varying vec3 vNn,vC,vD;flat varying vec4 vS;
      float h(vec2 p){p=fract(p*vec2(123.34,456.21));p+=dot(p,p+45.32);return fract(p.x*p.y);}
      void main(){float d=distance(vW,cameraPosition);vec3 c=vec3(.012,.02,.036)+uFlash*vec3(.1,.12,.17);
        if(abs(vNn.y)<.5){float u=abs(vNn.x)>.5?vL.z*vD.z:vL.x*vD.x;vec2 g=vec2(u*.62,vW.y*.46);vec2 id=floor(g)+floor(vS.x*91.),f=fract(g);
          float on=step(vS.y,h(id));float fl=step(.985,h(id+3.))*step(.5,sin(uT*7.+h(id)*40.));
          vec2 w=fwidth(g)*.8+.03;float win=smoothstep(.16-w.x,.16+w.x,f.x)*smoothstep(.84+w.x,.84-w.x,f.x)*smoothstep(.24-w.y,.24+w.y,f.y)*smoothstep(.76+w.y,.76-w.y,f.y);
          float far=smoothstep(.35,1.1,max(w.x,w.y));win=mix(win,.35,far);on=mix(on,1.-vS.y,far);
          vec3 wc=mix(vec3(1.,.72,.42),vec3(.5,.82,1.),step(.62,h(id+7.)));
          c+=wc*win*on*(1.-fl)*(.2+.8*h(id+1.))*.42;
          float ed=min(abs(vL.x+.5),abs(vL.x-.5));if(abs(vNn.x)>.5)ed=min(abs(vL.z+.5),abs(vL.z-.5));
          float ew=ed*(abs(vNn.x)>.5?vD.z:vD.x);c+=vC*smoothstep(.22,.1,ew)*vS.z*1.1;c+=vC*smoothstep(.28,.14,abs(vL.y*vD.y+1.2+vS.w*9.))*vS.z*1.5;}
        float fogd=1.-exp(-d*d*.000052);fogd=max(fogd,smoothstep(2.,-34.,vW.y)*.96);
        c=mix(c,uFog*.55+uMood*.1*smoothstep(26.,-26.,vW.y),fogd);gl_FragColor=vec4(c,1.);}` });
    const m = new THREE.InstancedMesh(g, mat, n), S = new Float32Array(n * 4), C = new Float32Array(n * 3), M = new THREE.Matrix4();
    for (let i = 0; i < n; i++) {
      const ringI = i < 44 ? 0 : i < 100 ? 1 : 2, a = (i / [44, 56, 70][ringI]) * TAU + rand(0.12), r = [rand(46, 62), rand(78, 110), rand(130, 200)][ringI], w = rand(9, 17) * (1 + ringI * 0.35);
      const top = ringI === 0 ? rand(-14, 24) : ringI === 1 ? rand(2, 48) : rand(18, 78);
      M.makeRotationY(Math.round(rand(3)) * 0.35); M.scale(new V3(w, 140, w * rand(0.7, 1.3))); M.setPosition(Math.cos(a) * r, top, Math.sin(a) * r); m.setMatrixAt(i, M);
      S.set([Math.random(), rand(0.62, 0.93), Math.random() < 0.36 ? 1 : 0, Math.random()], i * 4); const c = pick(NEON); C.set([c.r, c.g, c.b], i * 3);
    }
    g.setAttribute('iS', new THREE.InstancedBufferAttribute(S, 4)); g.setAttribute('iC', new THREE.InstancedBufferAttribute(C, 3)); m.frustumCulled = false; this.scene.add(m);

    // tall neon signs with abstract glyphs, and sky traffic
    const k = 34, sg = new THREE.PlaneGeometry(1, 1), sm = new THREE.ShaderMaterial({ side: THREE.DoubleSide, transparent: true, depthWrite: false, blending: THREE.AdditiveBlending, uniforms: { uT: uTime },
      vertexShader: 'attribute vec4 iS;attribute vec3 iC;varying vec2 vUv;varying vec4 vS;varying vec3 vC;varying float vF;void main(){vUv=uv;vS=iS;vC=iC;vec4 w=instanceMatrix*vec4(position,1.);vF=exp(-pow(distance(w.xyz,cameraPosition)*.0085,2.));gl_Position=projectionMatrix*viewMatrix*w;}',
      fragmentShader: /* glsl */`uniform float uT;varying vec2 vUv;varying vec4 vS;varying vec3 vC;varying float vF;float h(vec2 p){p=fract(p*vec2(123.34,456.21));p+=dot(p,p+45.32);return fract(p.x*p.y);}
      void main(){vec2 g=vec2(vUv.x*3.,vUv.y*3.*vS.y);vec2 id=floor(g/3.);vec2 c=floor(mod(g,3.)*1.67),f=fract(mod(g,3.)*1.67);float on=step(.44,h(c+id*7.+vS.x*50.));
        float cell=on*smoothstep(.02,.16,f.x)*smoothstep(.98,.84,f.x)*smoothstep(.02,.16,f.y)*smoothstep(.98,.84,f.y);
        vec2 e=min(vUv,1.-vUv)*vec2(1.,vS.y);float fr=smoothstep(.05,.02,min(e.x,e.y));float fk=.82+.18*step(.12,h(vec2(floor(uT*11.),vS.x)));
        gl_FragColor=vec4(vC*(cell*.85+fr*1.1+.04)*fk*vF,1.);}` });
    const si = new THREE.InstancedMesh(sg, sm, k), s2 = new Float32Array(k * 4), c2 = new Float32Array(k * 3), o = new THREE.Object3D();
    for (let i = 0; i < k; i++) {
      const a = (i / k) * TAU + rand(0.1), r = rand(39, 48), h = rand(9, 20), w = rand(2.4, 4.2); o.position.set(Math.cos(a) * r, rand(-9, 15), Math.sin(a) * r); o.lookAt(0, o.position.y, 0); o.rotateY(rand(-0.7, 0.7)); o.scale.set(w, h, 1); o.updateMatrix(); si.setMatrixAt(i, o.matrix);
      s2.set([Math.random(), h / w, 0, 0], i * 4); const c = pick(NEON); c2.set([c.r, c.g, c.b], i * 3);
    }
    sg.setAttribute('iS', new THREE.InstancedBufferAttribute(s2, 4)); sg.setAttribute('iC', new THREE.InstancedBufferAttribute(c2, 3)); si.frustumCulled = false; this.scene.add(si);
    const t = 90, tp = new Float32Array(t * 3), ts = new Float32Array(t * 4); for (let i = 0; i < t; i++) ts.set([rand(TAU), pick([34, 41, 70, 76]) + rand(3), pick([-7, 5, 13, 24]) + rand(1.5), rand(0.018, 0.05) * pick([-1, 1])], i * 4);
    const tg = new THREE.BufferGeometry(); tg.setAttribute('position', new THREE.BufferAttribute(tp, 3)); tg.setAttribute('s', new THREE.BufferAttribute(ts, 4));
    const tr = new THREE.Points(tg, new THREE.ShaderMaterial({ transparent: true, depthWrite: false, blending: THREE.AdditiveBlending, uniforms: { uT: uTime, uPx: (this.uPx = { value: 1 }) },
      vertexShader: 'attribute vec4 s;uniform float uT,uPx;varying vec3 vC;void main(){float a=s.x+uT*s.w;vec4 mv=viewMatrix*vec4(cos(a)*s.y,s.z,sin(a)*s.y,1.);vC=s.w>0.?vec3(1.,.8,.55):vec3(1.,.12,.16);gl_Position=projectionMatrix*mv;gl_PointSize=uPx*260./-mv.z;}',
      fragmentShader: 'varying vec3 vC;void main(){float r=length(gl_PointCoord*2.-1.);if(r>1.)discard;gl_FragColor=vec4(vC*pow(1.-r,2.5)*2.,1.);}' }));
    tr.frustumCulled = false; this.scene.add(tr);
  }

  buildFloor() {
    // Paving, puddles and the inlaid star chart are baked once into a texture.
    const size = 2048, rt = new THREE.WebGLRenderTarget(size, size, { generateMipmaps: true, minFilter: THREE.LinearMipmapLinearFilter, depthBuffer: false });
    rt.texture.anisotropy = Math.min(8, this.renderer.capabilities.getMaxAnisotropy());
    const q = new THREE.Mesh(new THREE.PlaneGeometry(2, 2), new THREE.ShaderMaterial({ uniforms: { uN: { value: this.noise } }, vertexShader: 'varying vec2 vUv;void main(){vUv=uv;gl_Position=vec4(position.xy,0.,1.);}',
      fragmentShader: /* glsl */`uniform sampler2D uN;varying vec2 vUv;
      float h(vec2 p){p=fract(p*vec2(123.34,456.21));p+=dot(p,p+45.32);return fract(p.x*p.y);}
      float ln(float d,float w){return smoothstep(w,w*.35,abs(d));}
      float poly(vec2 p,float n,float r){float a=atan(p.y,p.x),s=6.28318/n;return cos(floor(.5+a/s)*s-a)*length(p)-r;}
      mat2 rot(float a){float c=cos(a),s=sin(a);return mat2(c,-s,s,c);}
      void main(){vec2 p=(vUv*2.-1.)*26.;float r=length(p),a=atan(p.y,p.x);
        float n=texture2D(uN,vUv*2.3).r,n2=texture2D(uN,vUv*9.).g,n3=texture2D(uN,vUv*31.).r;
        float pud=smoothstep(.47,.60,n+.10*(n2-.5));
        // ring-shaped paving near the middle, square slabs further out
        float ring=floor(r/1.9),seg=floor(8.+ring*7.);float ga=a/6.28318*seg+ring*.5;
        float jr=smoothstep(.05,.0,abs(fract(r/1.9)-.0)*1.9)+smoothstep(.05,.0,(1.-fract(r/1.9))*1.9);
        float ja=smoothstep(.05,.0,min(fract(ga),1.-fract(ga))*6.28318*r/seg);
        float id=h(vec2(floor(ga),ring));
        vec2 s=p/2.6;s.x+=.5*mod(floor(s.y),2.);vec2 sf=fract(s);float js=smoothstep(.05,.0,min(min(sf.x,1.-sf.x),min(sf.y,1.-sf.y))*2.6);float ids=h(floor(s)+4.);
        float inner=step(r,15.2);float joint=mix(js,max(jr,ja),inner);float tone=mix(ids,id,inner);
        float alb=.45+.35*tone+.25*(n3-.5)-.35*joint-.12*pud;
        // star chart inlay
        float g=0.,w=.075;g+=ln(r-15.2,w*1.3)+ln(r-14.5,w*.6)+ln(r-9.,w)+ln(r-5.2,w)+ln(r-4.8,w*.6)+ln(r-1.7,w);
        g+=ln(poly(p,8.,9.*cos(3.14159/8.)),w*.8)*step(r,9.05);vec2 k=rot(.3927)*p;g+=ln(poly(p,4.,9.*cos(3.14159/4.)),w*.8)*step(r,9.05)*.9+ln(poly(rot(.7854)*p,4.,9.*cos(3.14159/4.)),w*.8)*step(r,9.05)*.9;
        g+=ln(poly(k,3.,2.6),w*.8)*step(r,5.2)+ln(poly(rot(3.14159)*k,3.,2.6),w*.8)*step(r,5.2);
        float tk=abs(fract(a/6.28318*72.)-.5)*r*6.28318/72.;g+=smoothstep(.05,.02,tk)*step(14.5,r)*step(r,15.2);
        float sp=abs(fract(a/6.28318*8.+.5)-.5)*r*6.28318/8.;g+=smoothstep(.06,.03,sp)*step(9.,r)*step(r,14.5)*.8;
        for(int i=0;i<16;i++){float t=float(i)*.3927+.196;vec2 c=vec2(cos(t),sin(t))*(i%2==0?11.6:7.);float d=length(p-c);g+=ln(d-.42,w*.7)+smoothstep(.16,.1,d);}
        gl_FragColor=vec4(pud,clamp(alb,0.,1.),clamp(g,0.,1.),n2);}` }));
    const sc = new THREE.Scene(); sc.add(q); this.renderer.setRenderTarget(rt); this.renderer.render(sc, new THREE.Camera()); this.renderer.setRenderTarget(null); q.material.dispose();

    this.refl = new THREE.WebGLRenderTarget(512, 256, { type: THREE.HalfFloatType, generateMipmaps: true, minFilter: THREE.LinearMipmapLinearFilter });
    this.reflCam = new THREE.PerspectiveCamera(); this.reflMat = new THREE.Matrix4();
    const u = this.fu = { uT: uTime, uMap: { value: rt.texture }, uN: { value: this.noise }, uRefl: { value: this.refl.texture }, uRM: { value: this.reflMat }, uROn: { value: 1 }, uInlay: { value: new THREE.Color('#2fb7c9') }, uPulse: { value: 0.35 }, uFlash: this.uFlash };
    const m = new THREE.MeshStandardMaterial({ color: '#ffffff', roughness: 0.6, metalness: 0.0 });
    m.onBeforeCompile = (s) => {
      Object.assign(s.uniforms, u);
      s.vertexShader = s.vertexShader.replace('#include <common>', '#include <common>\nvarying vec3 vWp;varying vec4 vRc;uniform mat4 uRM;')
        .replace('#include <begin_vertex>', '#include <begin_vertex>\nvec4 wp4=modelMatrix*vec4(position,1.);vWp=wp4.xyz;vRc=uRM*wp4;');
      s.fragmentShader = s.fragmentShader.replace('#include <common>', /* glsl */`#include <common>
        varying vec3 vWp;varying vec4 vRc;uniform float uT,uROn,uPulse,uFlash;uniform sampler2D uMap,uN,uRefl;uniform vec3 uInlay;
        float hh(vec2 p){p=fract(p*vec2(123.34,456.21));p+=dot(p,p+45.32);return fract(p.x*p.y);}
        vec2 drops(vec2 p,float s){vec2 g=p*s,id=floor(g),f=fract(g)-.5;float r=hh(id);float t=fract(uT*(.7+r*.6)+r*7.);vec2 o=(vec2(hh(id+3.),hh(id+5.))-.5)*.5;vec2 d=f-o;float l=length(d);float w=sin((l-t*.42)*46.)*smoothstep(.09,.0,abs(l-t*.42))*(1.-t);return d/(l+.001)*w;}
        vec4 fT;vec2 fR;`)
        .replace('#include <color_fragment>', /* glsl */`#include <color_fragment>
        fT=texture2D(uMap,vec2(vWp.x,-vWp.z)/52.+.5);float cd=distance(vWp,cameraPosition);
        fR=(drops(vWp.xz,1.1)+drops(vWp.xz+7.3,1.9))*smoothstep(34.,8.,cd)*(.25+.75*fT.r);
        diffuseColor.rgb=mix(vec3(.030,.036,.046),vec3(.105,.115,.135),fT.g)*(1.-.45*fT.r);`)
        .replace('#include <roughnessmap_fragment>', 'float roughnessFactor=mix(.52,.09,fT.r)+.1*(fT.a-.5);')
        .replace('#include <normal_fragment_maps>', 'normal=normalize(normal+(viewMatrix*vec4(fR.x*.5+(fT.a-.5)*.05*(1.-fT.r),0.,fR.y*.5,0.)).xyz);')
        .replace('#include <lights_fragment_end>', '#include <lights_fragment_end>\nreflectedLight.directDiffuse*=.5;reflectedLight.directSpecular=min(reflectedLight.directSpecular,vec3(.26));')
        .replace('#include <emissivemap_fragment>', /* glsl */`#include <emissivemap_fragment>
        float fl=length(vWp.xz);float wv=.5+.5*sin(fl*.9-uT*1.5);totalEmissiveRadiance+=uInlay*fT.b*(uPulse*(.35+wv*.9));
        if(uROn>.5){vec2 rc=vRc.xy/vRc.w+fR*.035+(fT.a-.5)*.012;float vd=max(0.,normalize(cameraPosition-vWp).y);float fr=.06+.94*pow(1.-vd,4.);
          vec3 rs=texture2D(uRefl,rc,.6).rgb*.6+texture2D(uRefl,rc+vec2(0.,.012),2.6).rgb*.4;vec3 rr=texture2D(uRefl,rc,4.2).rgb;
          totalEmissiveRadiance+=mix(rr*(.10+.42*fr),rs*(.26+.8*fr),fT.r);}
        else{totalEmissiveRadiance+=vec3(.05,.09,.13)*fT.r;}
        totalEmissiveRadiance+=vec3(.1,.13,.2)*uFlash;`);
    };
    const f = new THREE.Mesh(new THREE.CircleGeometry(25.4, 8).rotateX(-Math.PI / 2).rotateY(Math.PI / 8), m); f.receiveShadow = true; f.layers.set(1); this.floor = f; this.scene.add(f);
  }

  /** Draws the world upside down into a small texture that the puddles then show. */
  renderReflection(cam) {
    if (!this.reflOn) return;
    const r = this.renderer, c = this.reflCam, pos = _a.setFromMatrixPosition(cam.matrixWorld);
    if (pos.y < 0.05) return;
    const dir = _b.set(0, 0, -1).transformDirection(cam.matrixWorld), up = _d.set(0, 1, 0).transformDirection(cam.matrixWorld);
    c.position.set(pos.x, -pos.y, pos.z); c.up.set(up.x, -up.y, up.z);
    c.lookAt(pos.x + dir.x, -pos.y - dir.y, pos.z + dir.z); c.updateMatrixWorld(); c.projectionMatrix.copy(cam.projectionMatrix);
    this.reflMat.set(0.5, 0, 0, 0.5, 0, 0.5, 0, 0.5, 0, 0, 0.5, 0.5, 0, 0, 0, 1).multiply(c.projectionMatrix).multiply(c.matrixWorldInverse);
    const pl = _pl.setFromNormalAndCoplanarPoint(_n.set(0, 1, 0), _o).applyMatrix4(c.matrixWorldInverse), e = c.projectionMatrix.elements;
    _cp.set(pl.normal.x, pl.normal.y, pl.normal.z, pl.constant); _qq.set((Math.sign(_cp.x) + e[8]) / e[0], (Math.sign(_cp.y) + e[9]) / e[5], -1, (1 + e[10]) / e[14]);
    _cp.multiplyScalar(2 / _cp.dot(_qq)); e[2] = _cp.x; e[6] = _cp.y; e[10] = _cp.z + 1; e[14] = _cp.w; c.projectionMatrixInverse.copy(c.projectionMatrix).invert();
    const au = r.shadowMap.autoUpdate; r.shadowMap.autoUpdate = !this.moon.shadow.map; r.shadowMap.needsUpdate = false; r.setRenderTarget(this.refl); r.clear(); r.render(this.scene, c); r.setRenderTarget(null); r.shadowMap.autoUpdate = au;
  }
  setReflection(on, w, h) { this.reflOn = on; this.fu.uROn.value = on ? 1 : 0; if (on) this.refl.setSize(Math.max(64, w | 0), Math.max(64, h | 0)); }

  buildRoof() {
    const stone = [], glow = [], R = 24.3, S = (g, o) => stone.push(place(g, o)), L = (g, o) => glow.push(place(g, o));
    for (let i = 0; i < 8; i++) {
      const a = (i / 8) * TAU + Math.PI / 8 + Math.PI / 8, len = 2 * 25.4 * Math.sin(Math.PI / 8), x = Math.cos(a) * 23.6, z = Math.sin(a) * 23.6, ry = -a + Math.PI / 2;
      S(box(len, 0.85, 0.7), { p: [x, 0.42, z], r: [0, ry, 0], color: '#2a3140' }); S(box(len + 0.2, 0.16, 0.95), { p: [x, 0.93, z], r: [0, ry, 0], color: '#3a4354' });
      L(box(len * 0.94, 0.05, 0.05), { p: [Math.cos(a) * 23.22, 0.72, Math.sin(a) * 23.22], r: [0, ry, 0], color: i % 2 ? '#19c8e0' : '#ff2f7e' });
      // lantern pylons on the corners
      const b = a + Math.PI / 8, px = Math.cos(b) * R, pz = Math.sin(b) * R, rr = -b;
      S(cyl(0.42, 0.66, 3.6, 6), { p: [px, 1.8, pz], r: [0, rr, 0], color: '#343c4c', faceted: true }); S(cyl(0.75, 0.5, 0.3, 6), { p: [px, 3.7, pz], r: [0, rr, 0], color: '#4a556a', faceted: true });
      L(octa(0.42), { p: [px, 4.45, pz], s: [1, 1.7, 1], color: '#ffc26a' }); S(torus(0.75, 0.05, 20, 5), { p: [px, 4.45, pz], r: [Math.PI / 2 - 0.4, b, 0], color: '#8a7a55' });
    }
    // the broken sanctuary arch, water tower and masts give the roof a silhouette
    const arch = (a) => { const x = Math.cos(a) * 25.6, z = Math.sin(a) * 25.6, ry = -a - Math.PI / 2;
      S(torus(5.4, 0.55, 26, 6, Math.PI * 0.8), { p: [x, 2.4, z], r: [0, ry, 0.3], color: '#3c4658', faceted: true }); S(torus(4.5, 0.12, 30, 5, Math.PI * 1.05), { p: [x, 2.4, z], r: [0, ry, -0.05], color: '#8a7a55' });
      L(torus(4.95, 0.06, 40, 5, Math.PI * 0.76), { p: [x, 2.4, z], r: [0, ry, 0.33], color: '#39d8ff' }); };
    arch(-Math.PI / 2); arch(Math.PI * 0.17);
    const tx = -21, tz = 19.5; S(cyl(2.1, 2.1, 3.2, 14), { p: [tx - 4, 6.2, tz + 3], color: '#4a3b34' }); S(new THREE.ConeGeometry(2.4, 1.3, 14), { p: [tx - 4, 8.4, tz + 3], color: '#2e3644' }); for (const [i, k] of [[1, 1], [-1, 1], [1, -1], [-1, -1]]) S(cyl(0.12, 0.16, 6, 6), { p: [tx - 4 + i * 1.4, 1.7, tz + 3 + k * 1.4], color: '#2b323f' });
    for (const [x, z, h] of [[25, -14, 13], [26.6, -12, 9], [-26, -9, 11]]) { S(cyl(0.05, 0.14, h, 5), { p: [x, h / 2 - 1, z], color: '#3a4354' }); S(box(1.6, 0.06, 0.06), { p: [x, h * 0.7, z], color: '#3a4354' }); L(new THREE.SphereGeometry(0.14, 8, 6), { p: [x, h - 0.9, z], color: '#ff2030' }); }
    S(box(47, 60, 47), { p: [0, -30.3, 0], color: '#161d2a' }); // the tower we are standing on
    const a = new THREE.Mesh(merge(stone), new THREE.MeshStandardMaterial({ vertexColors: true, roughness: 0.62, metalness: 0.15 })); a.receiveShadow = true; this.scene.add(a);
    const gm = new THREE.MeshBasicMaterial({ vertexColors: true }); gm.color.setScalar(2.3); this.roofGlow = new THREE.Mesh(merge(glow), gm); this.scene.add(this.roofGlow);
  }

  buildRain() {
    const n = 900, g = new THREE.InstancedBufferGeometry(); g.setAttribute('position', new THREE.BufferAttribute(new Float32Array([-1, 0, 0, 1, 0, 0, 1, 1, 0, -1, 1, 0]), 3)); g.setIndex([0, 1, 2, 0, 2, 3]);
    g.setAttribute('s', new THREE.InstancedBufferAttribute(new Float32Array(n * 4).map(Math.random), 4)); this.rainGeo = g; g.instanceCount = n;
    const m = new THREE.ShaderMaterial({ transparent: true, depthWrite: false, blending: THREE.AdditiveBlending, side: THREE.DoubleSide, uniforms: { uT: uTime, uFlash: this.uFlash },
      vertexShader: /* glsl */`attribute vec4 s;uniform float uT;varying float vA;varying float vY;void main(){vec3 b=vec3(30.,17.,30.);vec3 w=vec3(-2.4,-24.,1.4)*(1.+s.w*.35);
        vec3 p=s.xyz*b+w*uT;vec3 o=cameraPosition-b*.5;p=mod(p-o,b)+o;vec3 d=normalize(w);vec3 sd=normalize(cross(d,cameraPosition-p));p+=sd*position.x*.0085-d*position.y*(.45+s.w*.5);
        vY=position.y;vA=smoothstep(15.,5.,distance(p.xz,cameraPosition.xz))*smoothstep(.8,2.5,distance(p,cameraPosition));gl_Position=projectionMatrix*viewMatrix*vec4(p,1.);}`,
      fragmentShader: 'uniform float uFlash;varying float vA,vY;void main(){gl_FragColor=vec4(vec3(.42,.62,.85)*(.2+uFlash*.6)*vA*(1.-vY),1.);}' });
    const r = new THREE.Mesh(g, m); r.frustumCulled = false; r.layers.set(1); r.renderOrder = 9; this.scene.add(r);
  }

  buildMist() {
    const mk = (y, rad, k, sc, hole) => { const m = new THREE.Mesh(new THREE.CircleGeometry(rad, 40).rotateX(-Math.PI / 2), new THREE.ShaderMaterial({ transparent: true, depthWrite: false, side: THREE.DoubleSide, uniforms: { uT: uTime, uN: { value: this.noise }, uMood: this.uMood, uK: { value: k }, uFlash: this.uFlash },
      vertexShader: 'varying vec3 vW;varying float vR;void main(){vW=(modelMatrix*vec4(position,1.)).xyz;vR=length(uv*2.-1.);gl_Position=projectionMatrix*viewMatrix*vec4(vW,1.);}',
      fragmentShader: `uniform float uT,uK,uFlash;uniform sampler2D uN;uniform vec3 uMood;varying vec3 vW;varying float vR;void main(){vec2 p=vW.xz*${sc};float n=texture2D(uN,p+uT*vec2(.006,.003)).r,n2=texture2D(uN,p*2.3-uT*vec2(.004,.009)).g;
        float a=smoothstep(.40,.86,n*.65+n2*.42)*uK*smoothstep(1.,.7,vR)*smoothstep(.4,3.5,abs(cameraPosition.y-vW.y))${hole ? '*smoothstep(20.,30.,length(vW.xz))' : ''};
        vec3 c=vec3(.05,.09,.145)+uMood*.24+vec3(.5,.1,.3)*.12*n2+uFlash*.3;gl_FragColor=vec4(c,a);}` }));
      m.position.y = y; m.layers.set(1); m.renderOrder = 4; this.scene.add(m); return m; };
    mk(-7, 210, 0.95, '.011', true); mk(-2.5, 150, 0.7, '.017', true); mk(0.35, 24, 0.3, '.034'); mk(0.95, 24, 0.2, '.05');
  }

  // ---------- breakable props ----------
  resetProps() {
    for (const p of this.props) { this.scene.remove(p.g); }
    this.props = [];
    const at = (kind, deg, r) => this.addProp(kind, Math.cos((deg * Math.PI) / 180) * r, Math.sin((deg * Math.PI) / 180) * r);
    for (const d of [45, 135, 225, 315]) at('pillar', d + rand(-6, 6), 15.6);
    for (const d of [8, 128, 248]) at('sign', d, 20);
    for (const d of [75, 192, 290]) at('ac', d + rand(-8, 8), 18);
    for (const d of [100, 205, 340]) at('skylight', d + rand(-5, 5), 12.4);
    for (const d of [60, 165, 262]) at('crate', d + rand(-9, 9), 19.2);
  }
  addProp(kind, x, z) {
    const K = (this.kinds ??= this.makeKinds())[kind], g = new THREE.Group(); g.position.set(x, 0, z); g.rotation.y = kind === 'sign' ? Math.atan2(-x, -z) : rand(TAU);
    for (const [geo, mat] of K.parts) { const m = new THREE.Mesh(geo, mat); m.castShadow = !mat.transparent; m.receiveShadow = true; g.add(m); }
    this.scene.add(g); this.props.push({ kind, g, hp: K.hp, max: K.hp, r: K.r, h: K.h, mass: K.mass, color: K.color ?? pick(NEON), base: K.base, v: new V3(), spin: 0, tilt: 0, tv: 0, hit: 0, rise: rand(0.4) });
  }
  makeKinds() {
    const std = new THREE.MeshStandardMaterial({ vertexColors: true, roughness: 0.6, metalness: 0.25 }), glass = new THREE.MeshPhysicalMaterial({ color: '#8fd8ff', roughness: 0.08, metalness: 0.1, transparent: true, opacity: 0.32, emissive: '#1b86a8', emissiveIntensity: 0.55, side: THREE.DoubleSide });
    const lit = new THREE.MeshBasicMaterial({ vertexColors: true }); lit.color.setScalar(2.2);
    const sign = new THREE.ShaderMaterial({ uniforms: { uT: uTime }, vertexShader: 'varying vec2 vUv;varying float vO;void main(){vUv=uv;vec4 w=modelMatrix*vec4(position,1.);vO=floor(w.x*.21+w.z*.13);gl_Position=projectionMatrix*viewMatrix*w;}',
      fragmentShader: /* glsl */`uniform float uT;varying vec2 vUv;varying float vO;float h(vec2 p){p=fract(p*vec2(123.34,456.21));p+=dot(p,p+45.32);return fract(p.x*p.y);}
      void main(){vec2 p=(vUv*2.-1.)*vec2(1.6,1.);float k=mod(vO,3.);vec3 a=k<.5?vec3(1.,.18,.48):k<1.5?vec3(.1,.85,1.):vec3(1.,.66,.2),b=k<.5?vec3(.2,.85,1.):k<1.5?vec3(.6,.3,1.):vec3(1.,.2,.35);
        float r=length(p-vec2(-.55,0.));float g=exp(-abs(r-.55)*30.)+exp(-abs(r-.38)*40.)*.7+smoothstep(.2,.17,length(p-vec2(-.55+sin(uT)*.38,cos(uT)*.38)));
        vec3 c=a*g;float bar=step(.1,p.x);float row=floor((p.y+.75)*5.);float w=h(vec2(row,vO+floor(uT*.4)))*1.1+.2;c+=b*bar*step(p.x-.2,w)*step(.2,p.x)*step(.3,fract((p.y+.75)*5.))*step(abs(p.y),.74)*.9;
        vec2 e=min(vUv,1.-vUv);c+=a*smoothstep(.03,.012,min(e.x*1.6,e.y))*1.3;c*=.8+.2*sin(vUv.y*190.);c*=.85+.15*step(.08,h(vec2(floor(uT*13.),vO)));gl_FragColor=vec4(c*1.5+a*.05,1.);}` });
    const M = (l) => merge(l.map(([g, o]) => place(g, o)));
    return {
      pillar: { hp: 90, r: 0.85, h: 5, mass: 9, base: new THREE.Color('#6b7383'), parts: [
        [M([[box(1.5, 0.5, 1.5), { p: [0, 0.25, 0], color: '#5b6474' }], [cyl(0.52, 0.6, 4, 8), { p: [0, 2.4, 0], color: '#7a8394', faceted: true }], [box(1.3, 0.4, 1.3), { p: [0, 4.6, 0], color: '#5b6474' }], [cyl(0.64, 0.64, 0.16, 8), { p: [0, 1.2, 0], color: '#8d7c52' }], [cyl(0.64, 0.64, 0.16, 8), { p: [0, 3.7, 0], color: '#8d7c52' }]]), std],
        [M([[torus(0.6, 0.035, 24, 5), { p: [0, 2.45, 0], r: [Math.PI / 2, 0, 0], color: '#ffb03a' }]]), lit]] },
      sign: { hp: 40, r: 1.1, h: 4.4, mass: 4, base: new THREE.Color('#2b3444'), parts: [
        [M([[box(0.14, 3, 0.14), { p: [-1.3, 1.3, -0.12], color: '#39445a' }], [box(0.14, 3, 0.14), { p: [1.3, 1.3, -0.12], color: '#39445a' }], [box(3.9, 2.35, 0.16), { p: [0, 3, -0.1], color: '#222b3a' }], [box(3.2, 0.12, 0.5), { p: [0, 0.06, 0], color: '#39445a' }]]), std],
        [new THREE.PlaneGeometry(3.6, 2.1).translate(0, 3, 0.02), sign]] },
      ac: { hp: 55, r: 1.15, h: 1.7, mass: 5, base: new THREE.Color('#7e8a99'), parts: [
        [M([[box(2.1, 1.35, 1.5), { p: [0, 0.82, 0], color: '#77838f' }], [box(2.2, 0.12, 1.6), { p: [0, 1.52, 0], color: '#56616e' }], [cyl(0.55, 0.6, 0.2, 14), { p: [0, 1.64, 0], color: '#39424e' }], ...[-0.45, -0.15, 0.15, 0.45].map((y) => [box(1.7, 0.1, 0.06), { p: [0, 0.8 + y, 0.77], r: [0.5, 0, 0], color: '#4a5562' }]), ...[0, 1, 2].map((i) => [box(0.98, 0.04, 0.16), { p: [0, 1.76, 0], r: [0, (i * Math.PI) / 3, 0.2], color: '#aab4bf' }])]), std],
        [M([[box(0.3, 0.06, 0.03), { p: [0.75, 1.3, 0.78], color: '#3dff9a' }]]), lit]] },
      skylight: { hp: 22, r: 1.35, h: 1.1, mass: 99, base: new THREE.Color('#9fdcff'), color: new THREE.Color('#5fe0ff'), parts: [
        [M([[box(2.7, 0.2, 0.16), { p: [0, 0.1, 1.27], color: '#3a4354' }], [box(2.7, 0.2, 0.16), { p: [0, 0.1, -1.27], color: '#3a4354' }], [box(0.16, 0.2, 2.7), { p: [1.27, 0.1, 0], color: '#3a4354' }], [box(0.16, 0.2, 2.7), { p: [-1.27, 0.1, 0], color: '#3a4354' }], ...[0, 1, 2, 3].map((i) => [cyl(0.035, 0.035, 2.06, 5), { p: [Math.cos(i * 1.5708 + 0.785) * 0.87, 0.62, Math.sin(i * 1.5708 + 0.785) * 0.87], r: [0, -(i * 1.5708 + 0.785), 1.03], color: '#566277' }])]), std],
        [new THREE.ConeGeometry(1.75, 1.02, 4, 1, true).rotateY(Math.PI / 4).translate(0, 0.66, 0), glass]] },
      crate: { hp: 32, r: 0.8, h: 1.2, mass: 2.5, base: new THREE.Color('#5a4c3c'), parts: [
        [M([[box(1.15, 1.05, 1.15), { p: [0, 0.54, 0], color: '#4b5668' }], ...[[1, 1], [1, -1], [-1, 1], [-1, -1]].map(([a, b]) => [box(0.13, 1.14, 0.13), { p: [a * 0.55, 0.56, b * 0.55], color: '#8d7c52' }]), [box(1.24, 0.1, 1.24), { p: [0, 1.08, 0], color: '#39434f' }]]), std],
        [M([[box(0.5, 0.07, 0.02), { p: [0, 0.65, 0.585], color: '#ff8a3a' }], [box(0.5, 0.07, 0.02), { p: [0, 0.65, -0.585], color: '#ff8a3a' }]]), lit]] },
    };
  }

  /** Damages every prop in a sphere and pushes it away. Returns how many were touched. */
  blast(p, r, dmg = 20, push = 6) {
    let n = 0;
    for (const o of this.props.slice()) {
      const d = flatDist(o.g.position, p); if (d > r + o.r || p.y > o.h + r) continue; n++;
      const k = 1 / o.mass; _a.set(o.g.position.x - p.x, 0, o.g.position.z - p.z).normalize(); if (o.mass < 50) { o.v.addScaledVector(_a, push * k * 2.4); o.spin += rand(-1, 1) * push * k; o.tv += push * k * 0.35; }
      this.hurtProp(o, dmg);
    }
    return n;
  }
  /** First prop touched by a small moving object, or undefined. */
  hitAt(p, r) { return this.props.find((o) => p.y < o.h + r && flatDist(o.g.position, p) < o.r + r); }
  /** Damages props along a line, for beams. */
  sweep(a, b, w, dmg) { for (const o of this.props.slice()) if (Math.min(a.y, b.y) < o.h && segDist(o.g.position, a, b) < o.r + w) this.hurtProp(o, dmg); }
  hurtProp(o, dmg) {
    if (o.dead) return; o.hp -= dmg; o.hit = 0.15;
    if (o.hp > 0) { if (dmg > 5) G.fx.debris({ x: o.g.position.x, y: o.h * 0.5, z: o.g.position.z }, 3, o.color, { base: o.base, speed: 4, size: 0.16 }); return; }
    o.dead = true; this.props.splice(this.props.indexOf(o), 1); this.scene.remove(o.g);
    const p = o.g.position, glassy = o.kind === 'skylight' || o.kind === 'sign';
    for (let k = 0; k < 3; k++) { _b.set(p.x, o.h * (0.2 + k * 0.32), p.z); G.fx.debris(_b, o.kind === 'pillar' ? 12 : 9, o.color, { base: o.base, speed: 8, size: o.kind === 'pillar' ? 0.34 : 0.22, glow: glassy ? 0.75 : 0.45, spread: o.r * 0.6 }); }
    G.fx.burst(_b, o.color, 26, 9); G.fx.flash(_b, o.color, 3, 0.25, { star: 0.5 }); G.fx.light(_b, o.color, 70, 0.35); G.fx.ring(p, o.color, { r1: 3.4, life: 0.45 });
    G.shake(0.16); G.audio?.play(glassy ? 'glass' : 'crumble', p); this.onBreak?.(o);
  }
  /** Pushes a walking circle out of props. */
  pushOut(p, r) {
    for (const o of this.props) { if (o.rise > 0) continue; const d = flatDist(o.g.position, p), m = o.r + r; if (d < m && d > 0.001 && p.y < o.h) { const k = (m - d) / d; const dx = (p.x - o.g.position.x) * k, dz = (p.z - o.g.position.z) * k; p.x += dx; p.z += dz; if (o.mass < 6) { o.v.x -= dx * 9 / o.mass; o.v.z -= dz * 9 / o.mass; } } }
  }

  strike() { this.uFlash.value = 1; this.boltT = 0; G.audio?.play('thunder'); }

  update(dt, cam) {
    // storm
    this.nextBolt -= dt; if (this.nextBolt < 0) { this.nextBolt = rand(11, 24); this.strike(); }
    if (this.boltT !== undefined) { this.boltT += dt; const t = this.boltT; this.uFlash.value = Math.max(0, Math.exp(-t * 5) * (0.6 + 0.4 * Math.sin(t * 60))) ; if (t > 1.4) this.boltT = undefined; }
    this.sky.position.copy(cam.position);
    // rim light always comes from behind the action, so figures stand out from the city
    const f = G.player?.pos ?? _o; _a.set(0, 0, -1).transformDirection(cam.matrixWorld); this.rim.position.set(f.x + _a.x * 10, 9, f.z + _a.z * 10); this.rim.target.position.set(f.x, 1, f.z); this.rim.target.updateMatrixWorld();
    for (const o of this.props) {
      const g = o.g; o.hit = Math.max(0, o.hit - dt);
      if (o.rise > 0) { o.rise -= dt * 0.9; g.position.y = -o.h * 1.05 * clamp(o.rise * 2.4) ** 2; } else g.position.y = 0;
      if (o.v.lengthSq() > 0.001 || Math.abs(o.tilt) > 0.001 || Math.abs(o.tv) > 0.01) {
        g.position.x += o.v.x * dt; g.position.z += o.v.z * dt; g.rotation.y += o.spin * dt; const k = Math.exp(-2.6 * dt); o.v.multiplyScalar(k); o.spin *= k;
        o.tv += (-o.tilt * 60 - o.tv * 6) * dt; o.tilt += o.tv * dt; g.rotation.z = clamp(o.tilt, -0.35, 0.35);
        const d = Math.hypot(g.position.x, g.position.z), m = 22.6 - o.r; if (d > m) { const nx = g.position.x / d, nz = g.position.z / d, s = o.v.x * nx + o.v.z * nz; g.position.x = nx * m; g.position.z = nz * m; if (s > 0) { o.v.x -= nx * s * 1.5; o.v.z -= nz * s * 1.5; if (s > 6) this.hurtProp(o, s * 3); } }
        for (const b of this.props) { if (b === o) continue; const dd = flatDist(b.g.position, g.position), mm = b.r + o.r; if (dd < mm && dd > 0.01) { const nx = (g.position.x - b.g.position.x) / dd, nz = (g.position.z - b.g.position.z) / dd; g.position.x += nx * (mm - dd) * 0.5; g.position.z += nz * (mm - dd) * 0.5; if (b.mass < 50) { b.v.x -= nx * 1.5 / b.mass; b.v.z -= nz * 1.5 / b.mass; } } }
      }
      const s = o.hit > 0 ? 1 + Math.sin(o.hit * 90) * 0.025 : 1; g.scale.setScalar(s);
    }
  }
}
const _a = new V3(), _b = new V3(), _d = new V3(), _n = new V3(), _o = new V3(), _pl = new THREE.Plane(), _cp = new THREE.Vector4(), _qq = new THREE.Vector4();
