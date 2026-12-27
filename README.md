# Volt Derby

An original side-view rocket-car football game for the browser. Blue against orange, 2v2 or 1v1, with bots or online.

## Run it

```
npm install
npm start          # then open http://localhost:3000
npm test
```

Needs Node 18 or newer. Set `PORT` to use another port.

## Play online

- Friends on the same network open `http://<your-ip>:3000`. For everyone else, deploy this folder to any host that runs Node and allows WebSockets. The start command is `npm start`.
- **Quick match** pairs players and fills empty seats with bots after 15 seconds. **Create room** gives a 4-character code to share.
- The server runs the physics. Each browser predicts its own car, so driving feels immediate.

## Controls

| Action | Keyboard | Gamepad |
| --- | --- | --- |
| Drive, or point the car in the air | WASD or arrows | Left stick |
| Jump, double jump, flip (jump + direction) | Space, right mouse | A |
| Boost (refills when your wheels touch a surface) | Shift, left mouse | B or right trigger |
| Roll over in the air | Q or E | X or bumpers |
| Quick chat, scores, ball to you (free play) | 1 to 8, Tab, R | |

Phones get touch controls.

## 3D models

`models/` holds the cars, ball and stadium as `.glb` files. `/models.html` is a viewer for them.

## Code

- `public/shared/`: physics (`sim.js`), bots (`bot.js`), match rules (`gameroom.js`), parts (`catalog.js`). Used by both browser and server.
- `public/js/`: rendering, models, effects, sound, menus and netcode.
- `server/`: web server and online rooms.
