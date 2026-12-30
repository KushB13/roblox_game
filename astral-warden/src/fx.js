// The effects engine: glowing shaders plus pooled sparks, debris, rings, flashes, ribbons and lights.
import * as THREE from 'three';
import { G, V3, TAU, clamp, rand, run, drop } from './core.js';

const add = { transparent: true, depthWrite: false, blending: THREE.AdditiveBlending, side: THREE.DoubleSide };
const NOISE = /* glsl */`
float h21(vec2 p){p=fract(p*vec2(123.34,456.21));p+=dot(p,p+45.32);return fract(p.x*p.y);}
float vn(vec2 p){vec2 i=floor(p),f=fract(p);f=f*f*(3.-2.*f);
 return mix(mix(h21(i),h21(i+vec2(1,0)),f.x),mix(h21(i+vec2(0,1)),h21(i+vec2(1,1)),f.x),f.y);}
float fbm(vec2 p){float s=0.,a=.5;for(int i=0;i<4;i++){s+=a*vn(p);p=p*2.03+17.;a*=.5;}return s;}`;
const VUV = /* glsl */`varying vec2 vUv;void main(){vUv=uv;gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);}`;
// For solid glowing shapes: passes the surface direction so edges can burn brighter.
const VFRES = /* glsl */`varying vec3 vN;varying vec3 vE;varying vec3 vP;varying vec2 vUv;
void main(){vec4 mv=modelViewMatrix*vec4(position,1.);vN=normalize(normalMatrix*normal);vE=normalize(-mv.xyz);vP=position;vUv=uv;gl_Position=projectionMatrix*mv;}`;

/** All shader time comes from here, so slow motion slows the shaders too. */
export const uTime = { value: 0 };

const lib = {};
function shader(name, make) {
  const base = (lib[name] ??= new THREE.ShaderMaterial(make()));
  const m = base.clone();
  m.uniforms.uT = uTime;
  return m;
}
const tint = (m, color, boost = 1) => { m.uniforms.uC.value.copy(color).multiplyScalar(boost); return m; };

/** Geometric sigil disc. `sides` picks the figure; `draw` 0..1 inks it in. */
export function sigilMat(color, { sides = 6, seed = 0, alpha = 1, boost = 1.6 } = {}) {
  const m = shader('sigil', () => ({
    ...add,
    uniforms: { uT: uTime, uC: { value: new THREE.Color() }, uA: { value: 1 }, uDraw: { value: 1 }, uN: { value: 6 }, uSeed: { value: 0 }, uHit: { value: 0 } },
    vertexShader: VUV,
    fragmentShader: /* glsl */`uniform float uT,uA,uDraw,uN,uSeed,uHit;uniform vec3 uC;varying vec2 vUv;${NOISE}
    mat2 rot(float a){float c=cos(a),s=sin(a);return mat2(c,-s,s,c);}
    float poly(vec2 p,float n,float r){float a=atan(p.y,p.x),s=6.28318/n;return cos(floor(.5+a/s)*s-a)*length(p)-r;}
    float ln(float d,float w){float f=fwidth(d);return smoothstep(w+f,w-f*.2,abs(d))+.28*exp(-abs(d)*34.);}
    void main(){vec2 p=vUv*2.-1.;float r=length(p);if(r>1.)discard;float a=atan(p.y,p.x);
      float g=0.;
      g+=ln(r-.955,.008)+ln(r-.80,.006)+ln(r-.30,.006);
      vec2 q=rot(uT*.5+uSeed)*p, k=rot(-uT*.8+uSeed)*p;
      float s=cos(3.14159/uN);
      g+=ln(poly(q,uN,.80*s),.007)+ln(poly(rot(3.14159/uN)*q,uN,.80*s),.007);
      g+=ln(poly(k,max(3.,uN*.5),.40),.007);
      float cell=floor((a+uT*.25)/6.28318*uN*4.);float inC=fract((a+uT*.25)/6.28318*uN*4.);
      float band=smoothstep(.02,.0,abs(r-.878)-.042);
      float gl=step(.35,h21(vec2(cell,uSeed+3.)))*step(abs(inC-.5),.12+.2*h21(vec2(cell,uSeed+9.)));
      gl*=step(.25,h21(vec2(cell,floor((r-.83)*36.)+uSeed)));
      g+=band*gl*.9;
      float sp=abs(fract(a/6.28318*uN+uT*.12)-.5);
      g+=smoothstep(.03,.0,sp*r)*smoothstep(.30,.34,r)*smoothstep(.8,.76,r)*.55;
      g+=exp(-abs(r-.55)*60.)*smoothstep(.09,.0,abs(fract(a/6.28318*uN*2.-uT*.2)-.5)-.18)*.7;
      float ink=smoothstep(uDraw*1.15,uDraw*1.15-.12,fract(a/6.28318+.25+uSeed*.1));
      if(uDraw>=1.)ink=1.;
      float fill=(1.-r)*.05+uHit*.6*exp(-r*2.);
      gl_FragColor=vec4(uC*(g+fill+uHit*g)*ink*uA,1.);}`,
  }));
  tint(m, color, boost);
  m.uniforms.uN.value = sides; m.uniforms.uSeed.value = seed; m.uniforms.uA.value = alpha;
  return m;
}

/** Glowing solid: bright at the silhouette, flowing noise inside. */
export function energyMat(color, { core = 0.35, edge = 1.6, power = 2.2, boost = 1.5, alpha = 1, flow = 1 } = {}) {
  const m = shader('energy', () => ({
    ...add, side: THREE.FrontSide,
    uniforms: { uT: uTime, uC: { value: new THREE.Color() }, uA: { value: 1 }, uCore: { value: 0.3 }, uEdge: { value: 1.5 }, uPow: { value: 2 }, uFlow: { value: 1 } },
    vertexShader: VFRES,
    fragmentShader: /* glsl */`uniform float uT,uA,uCore,uEdge,uPow,uFlow;uniform vec3 uC;varying vec3 vN,vE,vP;varying vec2 vUv;${NOISE}
    void main(){float f=pow(1.-abs(dot(normalize(vN),normalize(vE))),uPow);
      float n=fbm(vP.xy*3.+vP.z*2.+vec2(uT*uFlow,-uT*1.7*uFlow));
      vec3 c=uC*(uCore*(.5+n)+uEdge*f);c+=vec3(1.)*pow(f,3.)*uEdge*.25;
      gl_FragColor=vec4(c*uA,1.);}`,
  }));
  tint(m, color, boost);
  const u = m.uniforms; u.uCore.value = core; u.uEdge.value = edge; u.uPow.value = power; u.uA.value = alpha; u.uFlow.value = flow;
  return m;
}

/** Laser column. Runs along the cylinder's length with scrolling filaments. */
export function beamMat(color, { boost = 2, soft = 1.5, alpha = 1 } = {}) {
  const m = shader('beam', () => ({
    ...add,
    uniforms: { uT: uTime, uC: { value: new THREE.Color() }, uA: { value: 1 }, uSoft: { value: 1.5 }, uLen: { value: 10 } },
    vertexShader: VFRES,
    fragmentShader: /* glsl */`uniform float uT,uA,uSoft,uLen;uniform vec3 uC;varying vec3 vN,vE;varying vec2 vUv;${NOISE}
    void main(){float f=pow(abs(dot(normalize(vN),normalize(vE))),uSoft);
      float n=vn(vec2(vUv.x*14.,vUv.y*uLen*1.2-uT*26.));float n2=vn(vec2(vUv.x*6.+uT*3.,vUv.y*uLen*.4-uT*14.));
      float cap=smoothstep(0.,.02,vUv.y)*smoothstep(1.,.985,vUv.y);
      vec3 c=uC*f*(.45+1.1*n*n2+.3*n)+vec3(1.)*pow(f,6.)*.5;
      gl_FragColor=vec4(c*uA*(.35+.65*cap),1.);}`,
  }));
  tint(m, color, boost); m.uniforms.uSoft.value = soft; m.uniforms.uA.value = alpha;
  return m;
}

/** Swirling disc. mode 0: portal window, 1: black-hole accretion disc. */
export function swirlMat(color, color2, mode = 0, boost = 1.6) {
  const m = shader('swirl', () => ({
    ...add,
    uniforms: { uT: uTime, uC: { value: new THREE.Color() }, uC2: { value: new THREE.Color() }, uA: { value: 1 }, uMode: { value: 0 } },
    vertexShader: VUV,
    fragmentShader: /* glsl */`uniform float uT,uA,uMode;uniform vec3 uC,uC2;varying vec2 vUv;${NOISE}
    void main(){vec2 p=vUv*2.-1.;float r=length(p);if(r>1.)discard;float a=atan(p.y,p.x);
      float sw=a+3./(r+.15)-uT*(uMode>.5?5.:2.5);
      float n=fbm(vec2(cos(sw),sin(sw))*2.4+r*3.);float n2=fbm(vec2(cos(sw*2.),sin(sw*2.))*1.6-r*5.+uT);
      vec3 c;
      if(uMode>.5){float d=smoothstep(.22,.34,r)*smoothstep(1.,.45,r);c=mix(uC,uC2,n)*d*pow(n*1.7,2.2)*2.2+uC2*exp(-abs(r-.3)*30.)*1.5;}
      else{float rim=exp(-abs(r-.90)*26.)*(1.+n*1.5);c=uC*rim*1.6+mix(uC2,uC,r)*pow(n2*1.35,3.)*smoothstep(1.,.5,r)*.8;}
      gl_FragColor=vec4(c*uA,1.);}`,
  }));
  tint(m, color, boost); m.uniforms.uC2.value.copy(color2).multiplyScalar(boost); m.uniforms.uMode.value = mode;
  return m;
}

/** Shield shell. Geometry needs a `bary` attribute (see domeGeo) for its lit edges. */
export function shellMat(color, { boost = 1.3, edge = 1, alpha = 1 } = {}) {
  const m = shader('shell', () => ({
    ...add,
    uniforms: { uT: uTime, uC: { value: new THREE.Color() }, uA: { value: 1 }, uEdge: { value: 1 }, uHitP: { value: new V3(0, 1, 0) }, uHit: { value: 0 }, uUp: { value: 1 } },
    vertexShader: /* glsl */`attribute vec3 bary;varying vec3 vB,vN,vE,vP;void main(){vB=bary;vP=position;vec4 mv=modelViewMatrix*vec4(position,1.);vN=normalize(normalMatrix*position);vE=normalize(-mv.xyz);gl_Position=projectionMatrix*mv;}`,
    fragmentShader: /* glsl */`uniform float uT,uA,uEdge,uHit,uUp;uniform vec3 uC,uHitP;varying vec3 vB,vN,vE,vP;
    void main(){vec3 d=fwidth(vB);vec3 e=smoothstep(d*.4,d*1.9,vB);float ed=1.-min(min(e.x,e.y),e.z);
      float f=pow(1.-abs(dot(vN,vE)),2.4);float y=normalize(vP).y;
      float wave=exp(-abs(fract(y*.5-uT*.35)-.5)*14.);
      float hd=distance(normalize(vP),uHitP);float hit=uHit*(exp(-abs(hd-(1.-uHit)*1.6)*9.)*2.+exp(-hd*4.));
      float grow=smoothstep(uUp*2.05-1.,uUp*2.05-1.08,y);
      vec3 c=uC*(ed*uEdge*(.35+wave*1.2+hit)+f*.75+hit*.5+.015);
      gl_FragColor=vec4(c*uA*grow,1.);}`,
  }));
  tint(m, color, boost); m.uniforms.uEdge.value = edge; m.uniforms.uA.value = alpha;
  return m;
}
export function domeGeo(detail = 2) {
  if (domeGeo[detail]) return domeGeo[detail];
  const g = new THREE.IcosahedronGeometry(1, detail);
  const n = g.attributes.position.count, b = new Float32Array(n * 3);
  for (let i = 0; i < n; i++) b[i * 3 + (i % 3)] = 1;
  g.setAttribute('bary', new THREE.BufferAttribute(b, 3));
  g.shared = true;
  return (domeGeo[detail] = g);
}

/** Flat ground marker. shape 0 circle, 1 lane, 2 ring, 3 cone. `uP` fills it up as the hit gets closer. */
export function zoneMat(color, shape = 0, boost = 1.2) {
  const m = shader('zone', () => ({
    ...add,
    uniforms: { uT: uTime, uC: { value: new THREE.Color() }, uA: { value: 1 }, uP: { value: 0 }, uS: { value: 0 }, uIn: { value: 0.6 }, uAsp: { value: 1 } },
    vertexShader: VUV,
    fragmentShader: /* glsl */`uniform float uT,uA,uP,uS,uIn,uAsp;uniform vec3 uC;varying vec2 vUv;
    void main(){vec2 p=vUv*2.-1.;float r=length(p),v=0.;
      if(uS<.5){if(r>1.)discard;v=exp(-abs(r-.97)*40.)*1.4+step(r,uP)*.22+exp(-abs(r-uP)*26.)*.8+.05;v+=step(.8,fract((p.x+p.y)*7.-uT*.8))*.06;}
      else if(uS<1.5){float e=1.-abs(p.x);v=exp(-e*22.)*1.3+step(abs(p.x),uP)*.2+.05;v+=step(.72,fract(vUv.y*uAsp-abs(p.x)*.6-uT*2.2))*.2;}
      else if(uS<2.5){if(r>1.||r<uIn)discard;v=(exp(-abs(r-.985)*50.)+exp(-abs(r-uIn-.01)*50.))+.16*step(r,mix(uIn,1.,uP))+.05;}
      else{float a=abs(atan(p.x,p.y));if(r>1.||a>uIn)discard;v=exp(-abs(r-.98)*40.)+exp(-(uIn-a)*r*24.)+step(r,uP)*.22+.05;}
      gl_FragColor=vec4(uC*v*uA,1.);}`,
  }));
  tint(m, color, boost); m.uniforms.uS.value = shape;
  return m;
}

const ringGeo = new THREE.PlaneGeometry(2, 2); ringGeo.shared = true;
const cylGeo = new THREE.CylinderGeometry(1, 1, 1, 14, 1, true); cylGeo.shared = true;
cylGeo.translate(0, 0.5, 0); cylGeo.rotateX(Math.PI / 2); // runs from the origin along +Z
export const planeGeo = ringGeo;
export const beamGeo = cylGeo;

function ringMat() {
  return shader('ring', () => ({
    ...add,
    uniforms: { uT: uTime, uC: { value: new THREE.Color() }, uA: { value: 1 }, uW: { value: 0.12 }, uK: { value: 0 } },
    vertexShader: VUV,
    fragmentShader: /* glsl */`uniform float uT,uA,uW,uK;uniform vec3 uC;varying vec2 vUv;${NOISE}
    void main(){vec2 p=vUv*2.-1.;float r=length(p);if(r>1.)discard;float a=atan(p.y,p.x);
      float n=vn(vec2(a*6.,r*6.-uT*4.))*.6+vn(vec2(a*17.,r*3.+uT*3.))*.4;
      float d=1.-r;float v=smoothstep(uW,0.,d)*smoothstep(0.,.015,d)*(.5+n);v+=exp(-abs(d-.015)*90.)*1.6;
      if(uK>.5){float c=step(.55,vn(vec2(a*9.,r*5.)));v=smoothstep(1.,.1,r)*pow(1.-abs(vn(p*7.)-.5)*2.,9.)*1.6+exp(-r*5.)*.5*c;}
      gl_FragColor=vec4(uC*v*uA,1.);}`,
  }));
}
function slashMat() {
  return shader('slash', () => ({
    ...add,
    uniforms: { uT: uTime, uC: { value: new THREE.Color() }, uA: { value: 1 }, uP: { value: 0 }, uArc: { value: 2.4 }, uW: { value: 0.35 } },
    vertexShader: VUV,
    fragmentShader: /* glsl */`uniform float uT,uA,uP,uArc,uW;uniform vec3 uC;varying vec2 vUv;${NOISE}
    void main(){vec2 p=vUv*2.-1.;float r=length(p);float a=atan(p.x,p.y);float h=(a+uArc*.5)/uArc;if(r>1.||h<0.||h>1.)discard;
      float head=uP*1.5;float tail=smoothstep(head-.75,head,h)*step(h,head);
      float w=uW*tail*(1.-pow(abs(h*2.-1.),3.)*.7);float d=1.-r;
      float v=smoothstep(w,0.,d)*tail;float s=vn(vec2(r*42.,h*3.-uT*2.));
      vec3 c=uC*v*(.4+s*1.2)+vec3(1.)*exp(-d*60.)*tail*.9*step(.001,w);
      gl_FragColor=vec4(c*uA,1.);}`,
  }));
}
function glowMat() {
  return shader('glow', () => ({
    ...add, depthTest: true,
    uniforms: { uT: uTime, uC: { value: new THREE.Color() }, uA: { value: 1 }, uStar: { value: 0 }, uS: { value: 1 } },
    vertexShader: /* glsl */`uniform float uS;varying vec2 vUv;void main(){vUv=uv;vec4 mv=modelViewMatrix*vec4(0.,0.,0.,1.);mv.xy+=position.xy*uS;gl_Position=projectionMatrix*mv;}`,
    fragmentShader: /* glsl */`uniform float uA,uStar;uniform vec3 uC;varying vec2 vUv;
    void main(){vec2 p=vUv*2.-1.;float r=length(p);if(r>1.)discard;float g=pow(1.-r,3.)*.9+exp(-r*16.)*1.4;
      float st=max(exp(-abs(p.x)*46.)*pow(max(0.,1.-abs(p.y)),3.),exp(-abs(p.y)*46.)*pow(max(0.,1.-abs(p.x)),3.));
      gl_FragColor=vec4((uC*(g*(1.-uStar*.55)+st*uStar*2.2)+vec3(1.)*exp(-r*22.)*.8)*uA,1.);}`,
  }));
}

/** A ribbon that always faces the camera. Used for whips, trails, tethers and serpents. */
export class Ribbon {
  constructor(n, width, color, { boost = 1.7, taper = 1, flow = 6 } = {}) {
    this.n = n; this.width = width; this.taper = taper;
    this.pts = Array.from({ length: n }, () => new V3());
    const g = new THREE.BufferGeometry();
    this.pos = new Float32Array(n * 6);
    const uv = new Float32Array(n * 4), idx = [];
    for (let i = 0; i < n; i++) {
      uv.set([i / (n - 1), 0, i / (n - 1), 1], i * 4);
      if (i < n - 1) idx.push(i * 2, i * 2 + 1, i * 2 + 2, i * 2 + 1, i * 2 + 3, i * 2 + 2);
    }
    g.setAttribute('position', new THREE.BufferAttribute(this.pos, 3).setUsage(THREE.DynamicDrawUsage));
    g.setAttribute('uv', new THREE.BufferAttribute(uv, 2));
    g.setIndex(idx);
    this.mat = shader('ribbon', () => ({
      ...add,
      uniforms: { uT: uTime, uC: { value: new THREE.Color() }, uA: { value: 1 }, uTap: { value: 1 }, uFlow: { value: 6 } },
      vertexShader: VUV,
      fragmentShader: /* glsl */`uniform float uT,uA,uTap,uFlow;uniform vec3 uC;varying vec2 vUv;${NOISE}
      void main(){float d=abs(vUv.y-.5)*2.;float n=vn(vec2(vUv.x*18.-uT*uFlow,vUv.y*3.));
        float fade=mix(1.,1.-vUv.x,uTap);float w=smoothstep(1.,.0,d);
        vec3 c=uC*pow(w,1.6)*(.55+n)*fade+vec3(1.)*pow(w,9.)*.75*fade;gl_FragColor=vec4(c*uA,1.);}`,
    }));
    tint(this.mat, color, boost);
    this.mat.uniforms.uTap.value = taper; this.mat.uniforms.uFlow.value = flow;
    this.mesh = new THREE.Mesh(g, this.mat);
    this.mesh.frustumCulled = false; this.mesh.renderOrder = 6;
    G.scene.add(this.mesh);
  }
  set alpha(a) { this.mat.uniforms.uA.value = a; }
  fill(p) { for (const q of this.pts) q.copy(p); this.build(); return this; }
  /** Trail use: newest point first, older ones slide back. */
  push(p) {
    const last = this.pts.pop(); last.copy(p); this.pts.unshift(last); this.build();
  }
  build(widthAt) {
    const { pts, n, pos } = this, cam = G.camera.position;
    for (let i = 0; i < n; i++) {
      const p = pts[i], a = pts[Math.max(0, i - 1)], b = pts[Math.min(n - 1, i + 1)];
      _t.subVectors(b, a); _s.subVectors(cam, p); _s.cross(_t);
      const l = _s.length() || 1;
      const w = (widthAt ? widthAt(i / (n - 1)) : 1 - this.taper * 0.75 * (i / (n - 1))) * this.width * 0.5;
      _s.multiplyScalar(w / l);
      pos.set([p.x + _s.x, p.y + _s.y, p.z + _s.z, p.x - _s.x, p.y - _s.y, p.z - _s.z], i * 6);
    }
    this.mesh.geometry.attributes.position.needsUpdate = true;
  }
  /** Lets go of the ribbon and fades it out. */
  release(t = 0.25) {
    if (this.gone) return; this.gone = true;
    const a = this.mat.uniforms.uA.value;
    run({ life: t, update: (_, s) => { this.alpha = a * (1 - s / t); }, end: () => drop(this.mesh, true) });
  }
}
const _t = new V3(), _s = new V3();

const N_SPARK = 1300, N_RUB = 130, N_EMB = 150;

/** Pale colours look far brighter than red or violet at the same strength, so they are turned down to match. */
const even = (c) => 1.1 - 0.62 * Math.min(1, c.r * 0.3 + c.g * 0.6 + c.b * 0.1);

export class FX {
  constructor(scene) {
    this.scene = scene;
    this.group = new THREE.Group();
    scene.add(this.group);
    this.makeSparks(); this.makeDebris(); this.makeLights();
    this.pool = { ring: [], glow: [], slash: [] };
    this.trauma = 0;
  }

  // ---------- sparks: velocity-stretched quads, all in one draw call ----------
  makeSparks() {
    const g = new THREE.InstancedBufferGeometry();
    g.setAttribute('position', new THREE.BufferAttribute(new Float32Array([-1, -1, 0, 1, -1, 0, 1, 1, 0, -1, 1, 0]), 3));
    g.setIndex([0, 1, 2, 0, 2, 3]);
    this.sp = new Float32Array(N_SPARK * 4); this.sv = new Float32Array(N_SPARK * 4); this.sc = new Float32Array(N_SPARK * 3);
    this.sd = Array.from({ length: N_SPARK }, () => ({ life: 0, max: 1, grav: 0, drag: 0, size: 0.1, home: null }));
    const at = (a, n) => new THREE.InstancedBufferAttribute(a, n).setUsage(THREE.DynamicDrawUsage);
    g.setAttribute('iP', at(this.sp, 4)); g.setAttribute('iV', at(this.sv, 4)); g.setAttribute('iC', at(this.sc, 3));
    const m = new THREE.ShaderMaterial({
      ...add,
      vertexShader: /* glsl */`attribute vec4 iP,iV;attribute vec3 iC;varying vec2 vQ;varying vec3 vC;
      void main(){vQ=position.xy;vC=iC;vec4 mv=viewMatrix*vec4(iP.xyz,1.);vec3 v=(viewMatrix*vec4(iV.xyz,0.)).xyz;
        float l=length(v.xy);vec2 d=l>.001?v.xy/l:vec2(0.,1.);vec2 s=vec2(-d.y,d.x);
        float len=iP.w*(1.+l*iV.w);mv.xy+=d*position.y*len+s*position.x*iP.w;gl_Position=iP.w<=0.?vec4(2.,2.,2.,1.):projectionMatrix*mv;}`,
      fragmentShader: /* glsl */`varying vec2 vQ;varying vec3 vC;void main(){float r=length(vQ);if(r>1.)discard;float g=pow(1.-r,1.8);gl_FragColor=vec4(vC*g+vec3(1.)*pow(g,5.)*.6,1.);}`,
    });
    this.sparkMesh = new THREE.Mesh(g, m);
    this.sparkMesh.frustumCulled = false; this.sparkMesh.renderOrder = 7;
    this.group.add(this.sparkMesh);
    this.si = 0;
  }
  spark(p, vx, vy, vz, color, size = 0.06, life = 0.6, { grav = -6, drag = 1.6, stretch = 0.12, boost = 1.8, home = null } = {}) {
    const i = this.si; this.si = (i + 1) % N_SPARK;
    this.sp.set([p.x, p.y, p.z, size], i * 4); this.sv.set([vx, vy, vz, stretch], i * 4);
    this.sc.set([color.r * boost, color.g * boost, color.b * boost], i * 3);
    const d = this.sd[i]; d.life = d.max = life; d.grav = grav; d.drag = drag; d.size = size; d.home = home;
  }
  /** Sparks flying out in every direction (or along `dir`). */
  burst(p, color, n = 24, speed = 7, o = {}) {
    n = Math.ceil(n * (this.density ?? 1));
    for (let i = 0; i < n; i++) {
      const u = rand(-1, 1), a = rand(TAU), s = speed * rand(0.25, 1), q = Math.sqrt(1 - u * u);
      let x = q * Math.cos(a), y = u, z = q * Math.sin(a);
      if (o.dir) { const k = o.cone ?? 0.5; x = o.dir.x + x * k; y = o.dir.y + y * k; z = o.dir.z + z * k; }
      if (o.up) y = Math.abs(y) * o.up;
      this.spark(p, x * s, y * s, z * s, color, (o.size ?? 0.06) * rand(0.6, 1.4), (o.life ?? 0.6) * rand(0.6, 1.3), o);
    }
  }
  /** Sparks drawn inwards to a point: charging. */
  gather(p, color, n = 3, radius = 2.5, o = {}) {
    for (let i = 0; i < n; i++) {
      _t.set(rand(-1, 1), rand(-0.6, 1), rand(-1, 1)).normalize().multiplyScalar(radius * rand(0.6, 1));
      _s.copy(p).add(_t); const life = 0.45;
      this.spark(_s, -_t.x / life, -_t.y / life, -_t.z / life, color, 0.05, life, { grav: 0, drag: 0, stretch: 0.1, ...o });
    }
  }

  // ---------- debris: tumbling pieces that bounce on the roof ----------
  makeDebris() {
    const shard = new THREE.TetrahedronGeometry(1, 0); shard.scale(1, 0.5, 0.8); shard.computeVertexNormals();
    const mk = (n, mat, shadow) => {
      const m = new THREE.InstancedMesh(shard, mat, n);
      m.frustumCulled = false; m.castShadow = shadow; m.instanceMatrix.setUsage(THREE.DynamicDrawUsage);
      const items = Array.from({ length: n }, (_, i) => { m.setMatrixAt(i, _zero); m.setColorAt(i, _c.set(1, 1, 1)); return { life: 0, p: new V3(), v: new V3(), q: new THREE.Quaternion(), w: new V3(), s: 0.1 }; });
      this.group.add(m);
      return { m, items, i: 0, n };
    };
    this.rubble = mk(N_RUB, new THREE.MeshStandardMaterial({ roughness: 0.7, metalness: 0.2 }), true);
    this.embers = mk(N_EMB, new THREE.MeshBasicMaterial({ toneMapped: true }), false);
  }
  /** Throws solid pieces. `glow` 0..1 is the share that burn with `color`. */
  debris(p, n, color, { glow = 0.5, speed = 7, size = 0.22, spread = 0.5, base = _grey, boost = 2.2 } = {}) {
    n = Math.ceil(n * (this.density ?? 1));
    for (let i = 0; i < n; i++) {
      const hot = Math.random() < glow, set = hot ? this.embers : this.rubble, d = set.items[set.i];
      d.p.set(p.x + rand(-spread, spread), Math.max(0.1, p.y + rand(-spread, spread)), p.z + rand(-spread, spread));
      d.v.set(rand(-1, 1), rand(0.2, 1.2), rand(-1, 1)).normalize().multiplyScalar(speed * rand(0.4, 1.1));
      d.w.set(rand(-9, 9), rand(-9, 9), rand(-9, 9)); d.q.random(); d.s = size * rand(0.4, 1.3) * (hot ? 0.7 : 1); d.life = rand(1.4, 3);
      set.m.setColorAt(set.i, hot ? _c.copy(color).multiplyScalar(boost) : _c.copy(base).multiplyScalar(rand(0.6, 1.3)));
      set.m.instanceColor.needsUpdate = true;
      set.i = (set.i + 1) % set.n;
    }
  }

  // ---------- lights: a fixed set, moved to wherever the action is ----------
  makeLights() {
    this.lights = Array.from({ length: 3 }, () => {
      const l = new THREE.PointLight(0xffffff, 0, 16, 1.8); l.userData = { t: 1, life: 1, power: 0 };
      this.scene.add(l); return l;
    });
  }
  light(p, color, power = 40, life = 0.3) {
    const l = this.lights.reduce((a, b) => (a.intensity <= b.intensity ? a : b));
    l.position.copy(p); l.position.y = Math.max(0.8, l.position.y); l.color.copy(color);
    l.userData = { t: 0, life, power }; l.intensity = power;
    return l;
  }

  // ---------- pooled one-shot shapes ----------
  grab(kind, geo, make) {
    const free = this.pool[kind].find((m) => !m.visible);
    if (free) { free.visible = true; return free; }
    const m = new THREE.Mesh(geo, make()); m.renderOrder = 5; m.frustumCulled = false;
    this.pool[kind].push(m); this.group.add(m); return m;
  }
  /** Shockwave ring. Lies flat unless `quat` is given. `crack` draws glowing floor cracks instead. */
  ring(p, color, { r0 = 0.3, r1 = 5, life = 0.5, width = 0.16, quat = null, boost = 1.6, crack = false } = {}) {
    const m = this.grab('ring', ringGeo, ringMat), u = m.material.uniforms;
    m.position.copy(p); if (!quat) m.position.y = Math.max(0.04, p.y);
    if (quat) m.quaternion.copy(quat); else m.rotation.set(-Math.PI / 2, 0, rand(TAU));
    u.uC.value.copy(color).multiplyScalar(boost * even(color)); u.uW.value = width; u.uK.value = crack ? 1 : 0; u.uA.value = 1; m.scale.setScalar(r0);
    run({ life, update: (_, t) => { const k = t / life; m.scale.setScalar(crack ? r1 : r0 + (r1 - r0) * (1 - (1 - k) ** 2.4)); u.uA.value = crack ? 1 - k * k : (1 - k) ** 1.4; }, end: () => { m.visible = false; } });
  }
  crack(p, color, radius = 3, life = 2.5) { this.ring({ x: p.x, y: 0.035, z: p.z }, color, { r1: radius, life, crack: true }); }
  /** Bright bloom of light. `star` 0..1 adds a four-point flare. */
  flash(p, color, size = 2, life = 0.18, { star = 0, boost = 2.2 } = {}) {
    const m = this.grab('glow', ringGeo, glowMat), u = m.material.uniforms; const near = G.camera.position.distanceTo(p); size = Math.min(size, 0.5 + near * 0.32); if (near < 5) boost *= 0.35 + near * 0.13; // close to the lens it must not fill the screen
    m.position.copy(p); u.uC.value.copy(color).multiplyScalar(boost * even(color)); u.uStar.value = star; u.uA.value = 1;
    run({ life, update: (_, t) => { const k = t / life; u.uS.value = size * (0.55 + 0.45 * Math.sqrt(k)); u.uA.value = (1 - k) ** 1.6; }, end: () => { m.visible = false; } });
    u.uS.value = size * 0.55;
    return m;
  }
  /** Crescent sweep. `quat` orients the arc's plane. */
  slash(p, quat, color, { radius = 2.4, arc = 2.6, life = 0.26, width = 0.4, boost = 1.8, flip = false } = {}) {
    const m = this.grab('slash', ringGeo, slashMat), u = m.material.uniforms;
    m.position.copy(p); m.quaternion.copy(quat); m.scale.set(flip ? -radius : radius, radius, radius);
    u.uC.value.copy(color).multiplyScalar(boost); u.uArc.value = arc; u.uW.value = width; u.uP.value = 0; u.uA.value = 1;
    run({ life, update: (_, t) => { const k = t / life; u.uP.value = Math.min(1.1, k * 1.35); u.uA.value = 1 - clamp((k - 0.55) / 0.45); }, end: () => { m.visible = false; } });
  }
  /** The standard hit: flash, sparks, ring and light, scaled by `power`. */
  impact(p, color, power = 1) {
    this.flash(p, color, 0.9 + power * 0.9, 0.13 + power * 0.05, { star: 0.7, boost: 1 });
    this.burst(p, color, 10 + power * 14, 5 + power * 4, { size: 0.05 + power * 0.012 });
    this.light(p, color, 6 + power * 9, 0.22);
    if (power > 1) this.ring(p, color, { r1: 1.2 + power * 1.1, life: 0.32, width: 0.08, boost: 0.8, quat: G.camera.quaternion });
  }
  /** Big blast at ground level. */
  explode(p, color, radius = 4, { hot = null, debris = 12 } = {}) {
    const c2 = hot ?? color;
    this.flash(p, c2, radius * 1.3, 0.32, { star: 0.5, boost: 1.7 });
    this.flash(p, color, radius * 1.7, 0.45, { boost: 0.5 });
    this.ring({ x: p.x, y: 0.06, z: p.z }, color, { r1: radius * 1.25, life: 0.55, width: 0.3, boost: 2 });
    this.burst(p, color, 46, radius * 3.4, { size: 0.09, life: 0.8 });
    this.burst(p, c2, 22, radius * 2, { size: 0.12, life: 0.55, up: 1.4 });
    this.debris(p, debris, color, { speed: radius * 2.2 });
    this.light(p, color, 80, 0.45);
    this.crack(p, color, radius * 0.85);
  }

  /** Builds a two-layer beam. Call set(from, to, width) each frame and free() at the end. */
  beam(color, core, { boost = 2 } = {}) {
    const g = new THREE.Group(), a = new THREE.Mesh(cylGeo, beamMat(color, { boost, soft: 1.3 })), b = new THREE.Mesh(cylGeo, beamMat(core, { boost: 2.6, soft: 2.4 }));
    a.renderOrder = b.renderOrder = 5; g.add(a, b); this.group.add(g);
    return {
      group: g,
      set(from, to, w, alpha = 1) {
        const len = from.distanceTo(to) || 0.01; g.position.copy(from); g.lookAt(to);
        a.scale.set(w, w, len); b.scale.set(w * 0.42, w * 0.42, len);
        a.material.uniforms.uLen.value = b.material.uniforms.uLen.value = len;
        a.material.uniforms.uA.value = b.material.uniforms.uA.value = alpha;
      },
      free: () => drop(g),
    };
  }

  shake(a) { this.trauma = Math.min(1, this.trauma + a); }

  update(dt, real) {
    uTime.value += dt;
    this.trauma = Math.max(0, this.trauma - real * 1.7);
    // sparks
    const { sp, sv, sd } = this;
    for (let i = 0; i < N_SPARK; i++) {
      const d = sd[i]; if (d.life <= 0) continue;
      const j = i * 4; d.life -= dt;
      if (d.life <= 0) { sp[j + 3] = 0; continue; }
      if (d.home) {
        const h = d.home, k = 9 * dt; sv[j] += (h.x - sp[j]) * k * 6 - sv[j] * k * 0.5; sv[j + 1] += (h.y - sp[j + 1]) * k * 6 - sv[j + 1] * k * 0.5; sv[j + 2] += (h.z - sp[j + 2]) * k * 6 - sv[j + 2] * k * 0.5;
      }
      const f = Math.exp(-d.drag * dt); sv[j] *= f; sv[j + 1] = (sv[j + 1] + d.grav * dt) * f; sv[j + 2] *= f;
      sp[j] += sv[j] * dt; sp[j + 1] += sv[j + 1] * dt; sp[j + 2] += sv[j + 2] * dt;
      if (sp[j + 1] < 0.03 && d.grav < 0) { sp[j + 1] = 0.03; sv[j + 1] *= -0.45; }
      sp[j + 3] = d.size * Math.min(1, (d.life / d.max) * 1.8);
    }
    const at = this.sparkMesh.geometry.attributes; at.iP.needsUpdate = at.iV.needsUpdate = at.iC.needsUpdate = true;
    // debris
    for (const set of [this.rubble, this.embers]) {
      let moved = false;
      for (let i = 0; i < set.n; i++) {
        const d = set.items[i]; if (d.life <= 0) continue; moved = true;
        d.life -= dt;
        if (d.life <= 0) { set.m.setMatrixAt(i, _zero); continue; }
        d.v.y -= 20 * dt; d.p.addScaledVector(d.v, dt);
        if (d.p.y < d.s * 0.4) { d.p.y = d.s * 0.4; if (d.v.y < 0) d.v.y *= -0.38; d.v.x *= 0.72; d.v.z *= 0.72; d.w.multiplyScalar(0.7); }
        _q.set(d.w.x * dt * 0.5, d.w.y * dt * 0.5, d.w.z * dt * 0.5, 1).normalize(); d.q.multiply(_q);
        const s = d.s * Math.min(1, d.life * 2.2);
        set.m.setMatrixAt(i, _m.compose(d.p, d.q, _s.set(s, s, s)));
      }
      if (moved) set.m.instanceMatrix.needsUpdate = true;
    }
    for (const l of this.lights) {
      const u = l.userData; u.t += dt; l.intensity = u.t < u.life ? u.power * (1 - u.t / u.life) ** 1.5 : 0;
    }
  }

  /** One of everything, so shaders compile on the loading screen and not in the middle of a fight. */
  warmup() {
    const g = new THREE.Group(), w = new THREE.Color(1, 1, 1), put = (geo, mat) => { const m = new THREE.Mesh(geo, mat); m.position.y = -50; m.frustumCulled = false; g.add(m); };
    put(ringGeo, sigilMat(w)); put(domeGeo(1), energyMat(w)); put(cylGeo, beamMat(w)); put(ringGeo, swirlMat(w, w)); put(domeGeo(1), shellMat(w));
    put(ringGeo, zoneMat(w)); put(ringGeo, ringMat()); put(ringGeo, slashMat()); put(ringGeo, glowMat());
    const r = new Ribbon(4, 0.1, w); r.fill(new V3(0, -50, 0)); g.add(r.mesh);
    this.scene.add(g);
    return () => { this.scene.remove(g); };
  }
}
const _m = new THREE.Matrix4(), _q = new THREE.Quaternion(), _c = new THREE.Color(), _grey = new THREE.Color('#59616e');
const _zero = new THREE.Matrix4().makeScale(0, 0, 0);
