// Edit the services here. `room` is the room the camera visits, `look` nudges the view.
export const SERVICES = [
  { id: 'standard', room: 'living', title: 'Standard cleaning', text: 'The regular reset. Everything you see, wiped, vacuumed and mopped.', list: ['Counters', 'Bathrooms', 'Beds made', 'Floors'], look: [0, 1.35, 0, 7.6, 0.5] },
  { id: 'upholstery', room: 'living', title: 'Upholstery cleaning', text: 'Cushions vacuumed, then the spots on your couch and furniture fabric treated.', list: ['Cushions', 'Couch', 'Fabric chairs'], look: [0.1, 0.85, -0.9, 4.6, -1.1] },
  { id: 'housekeeping', room: 'kitchen', title: 'General housekeeping', text: 'Tidying, washing the dishes, making the beds, and cleaning the rooms your family uses most.', list: ['Dishes', 'Tidying', 'Beds', 'Family rooms'], look: [0, 1.25, 0, 7.4, 1] },
  { id: 'deep', room: 'bathroom', title: 'Deep cleaning', text: 'Detailed scrubbing in the places a quick clean skips.', list: ['Baseboards', 'Grout', 'Ceiling fans', 'Microwaves'], look: [0, 1.3, 0, 7.4, 0.8] },
  { id: 'mattress', room: 'bedroom', title: 'Mattress cleaning', text: 'Vacuumed and spot-treated, so the bed is as clean as the sheets.', list: ['Vacuuming', 'Spot treatment'], look: [-0.3, 1.2, 0, 6.8, -0.9] },
  { id: 'windows', room: 'bedroom', title: 'Window cleaning', text: 'Inside and out. We do the glass, the sills, the tracks and any outside panes we can reach.', list: ['Inside glass', 'Sills', 'Tracks', 'Reachable outside panes'], look: [1.1, 1.7, -1.8, 4.4, -0.7] },
  { id: 'moving', room: 'empty', title: 'Move-in and move-out', text: 'The whole property, emptied or about to be filled. We get inside the things you usually can’t.', list: ['Inside cabinets', 'Ovens', 'Refrigerators', 'All floors'], look: [0, 1.3, 0, 7.4, -0.8] },
  { id: 'office', room: 'office', title: 'Office and workplace', text: 'For small offices, on a schedule or after hours, so nobody works around a vacuum.', list: ['Desks', 'Break rooms', 'Restrooms'], look: [0, 1.3, 0, 7.4, -1] },
];
export const OFTEN = ['Weekly', 'Every two weeks', 'Just once'];
export const PHONE = '+12144328980';
const p = (d) => `<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="${d}"/></svg>`;
export const ICONS = {
  kitchen: p('M5 11h14v5a4 4 0 0 1-4 4H9a4 4 0 0 1-4-4zM3 11h18M9 7V4M15 7V4M12 7V5'),
  living: p('M6 11V8a2 2 0 0 1 2-2h8a2 2 0 0 1 2 2v3M3 12a2 2 0 0 1 4 0v2h10v-2a2 2 0 0 1 4 0v6H3zM6 18v2M18 18v2'),
  office: p('M4 5h16v11H4zM12 16v4M8 20h8'),
  bathroom: p('M3 12h18v2a5 5 0 0 1-5 5H8a5 5 0 0 1-5-5zM6 12V6a2 2 0 0 1 4 0M7 19v2M17 19v2'),
  bedroom: p('M3 19V6M3 16h18v3M21 16v-3a3 3 0 0 0-3-3h-8v6M6.500 11.500h.01'),
  empty: p('M4 8l8-4 8 4v8l-8 4-8-4zM4 8l8 4 8-4M12 12v8'),
};
export const COLORS = { kitchen: '#86dcc4', living: '#ffb3c6', office: '#8fc4ff', bathroom: '#cfe3ff', bedroom: '#ffb88a', empty: '#ffe07a' };
