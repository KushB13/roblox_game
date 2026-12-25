-- The 36 fantasy elements, in six tiers of six.
-- Elements are ingredients only. Nothing in the combat code can cast one.
local tiers = {
	{
		{ "Fire", 255, 98, 40, "The restless ember every forge is built around." },
		{ "Water", 52, 138, 255, "Patient, heavy, and always looking for a way in." },
		{ "Earth", 158, 110, 66, "Slow strength borrowed from deep ground." },
		{ "Air", 206, 236, 244, "Unseen hands that carry everything else." },
		{ "Metal", 164, 174, 188, "The memory of every machine ever built." },
		{ "Lightning", 255, 230, 74, "A decision made faster than thought." },
	},
	{
		{ "Ice", 156, 232, 255, "Stillness with an edge." },
		{ "Sand", 230, 198, 122, "A million tiny teeth." },
		{ "Nature", 86, 190, 78, "Growth that refuses to ask permission." },
		{ "Steam", 226, 226, 232, "Pressure looking for a door." },
		{ "Sound", 255, 142, 206, "A shape that only exists while it moves." },
		{ "Light", 255, 250, 200, "Reveals, warms, and cuts." },
	},
	{
		{ "Lava", 255, 66, 20, "Earth that remembers being fire." },
		{ "Poison", 158, 226, 40, "Victory by patience." },
		{ "Crystal", 126, 246, 226, "Order grown one facet at a time." },
		{ "Magnetism", 226, 60, 92, "Longing and refusal in one force." },
		{ "Shadow", 74, 58, 112, "What light leaves behind on purpose." },
		{ "Smoke", 122, 122, 132, "A wall you can walk through." },
	},
	{
		{ "Storm", 88, 116, 190, "The sky losing its temper." },
		{ "Glass", 194, 240, 236, "Beautiful, until it is sharp." },
		{ "Bloom", 255, 122, 172, "A sudden and unreasonable spring." },
		{ "Moon", 196, 204, 246, "Pulls on everything, quietly." },
		{ "Star", 255, 214, 104, "A wish with weight behind it." },
		{ "Energy", 72, 255, 188, "Pure willingness to happen." },
	},
	{
		{ "Gravity", 98, 66, 206, "The oldest argument there is." },
		{ "Plasma", 255, 88, 246, "Fire that has given up on being gentle." },
		{ "Illusion", 214, 150, 255, "True for exactly as long as needed." },
		{ "Kinetic", 255, 160, 60, "Motion, saved for later." },
		{ "Radiation", 186, 255, 58, "A glow that keeps its own time." },
		{ "Dream", 150, 168, 255, "The place machines go when powered down." },
	},
	{
		{ "Space", 40, 48, 128, "All the room between every spark." },
		{ "Time", 222, 184, 112, "It was always going to be here." },
		{ "Void", 40, 22, 60, "The part of the map left blank." },
		{ "Chaos", 255, 44, 108, "Every outcome at once." },
		{ "Spirit", 176, 255, 236, "The spark that signs its name." },
		{ "Dimension", 66, 232, 214, "A door folded flat." },
	},
}

local list, byName = {}, {}
for tier, group in tiers do
	for _, row in group do
		local element = {
			name = row[1],
			color = { row[2], row[3], row[4] },
			desc = row[5],
			tier = tier,
			order = #list + 1,
		}
		table.insert(list, element)
		byName[element.name] = element
	end
end

return { list = list, byName = byName, tierCount = #tiers }
