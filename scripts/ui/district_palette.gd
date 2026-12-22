extends RefCounted
## The twelve districts' inks (Dec 22, 2026). Every district prints on its own paper with its own ink and one colour of
## its own; red is always ours and slate is always theirs. The pages (district_looks.gd) and the posters behind them
## (tools/districts/shoot.gd) both read this, so a colour changed here changes in both once the posters are shot again.

const RED := Color("c8261c")
const SLATE := Color("455c75")
const CREAM := Color("efe4c8")

const PALETTE := {
	"rail_yards": {"paper": "d9d3c3", "ink": "17130f", "accent": "c9652a", "glow": "ffb84a", "far": "c9c9bd", "sky": "d3cfc0", "haze": 60.0, "lift": 0.02},
	"saltmarket": {"paper": "f0dfb4", "ink": "1a1210", "accent": "e0a020", "glow": "f2b440", "far": "f0dfb4", "sky": "f0dfb4", "haze": 34.0, "lift": 0.05},
	"lantern_row": {"paper": "6a5ab0", "ink": "120d24", "accent": "f6a92c", "glow": "ffc45e", "far": "3a2f70", "sky": "2a2152", "haze": 40.0, "lift": -0.12, "people": "efe0c2"},
	"harbor_gate": {"paper": "dcebe4", "ink": "0b2226", "accent": "2c9c98", "glow": "ffd98a", "far": "a9d2cc", "sky": "bfe0d8", "haze": 60.0, "lift": 0.04},
	"foundry_flats": {"paper": "a8552e", "ink": "160b08", "accent": "ffb12e", "glow": "ffb12e", "far": "6b2c16", "sky": "3a170d", "haze": 60.0, "lift": -0.06, "people": "f0c79a"},
	"chapel_hill": {"paper": "f2e8d8", "ink": "2a1426", "accent": "c0588a", "glow": "f2b25a", "far": "ecd3d3", "sky": "ecd3d3", "haze": 70.0, "lift": 0.08},
	"brightwater": {"paper": "f3f1e4", "ink": "1c2a24", "accent": "4f8f5f", "glow": "f3dc9a", "far": "f3f1e4", "sky": "d9e6dc", "haze": 60.0, "lift": 0.12},
	"exchange": {"paper": "e4e2ee", "ink": "10141c", "accent": "3fb98a", "glow": "58d6a4", "far": "c9cbdc", "sky": "cfd2e2", "haze": 70.0, "lift": 0.06},
	"northgate": {"paper": "c4d2e0", "ink": "0c1420", "accent": "6fa0dc", "glow": "eef6ff", "far": "a9bccf", "sky": "b3c5d6", "haze": 70.0, "lift": 0.0},
	"broadcast_hill": {"paper": "f7cdbb", "ink": "1f1430", "accent": "2f9fa8", "glow": "fff0a8", "far": "f3b3a0", "sky": "f3b3a0", "haze": 80.0, "lift": 0.04},
	"kell": {"paper": "d2d2ca", "ink": "131313", "accent": "d8c94a", "glow": "e6d75a", "far": "b4b4ac", "sky": "b9b9b1", "haze": 70.0, "lift": -0.02},
	"continuity_square": {"paper": "e2cd92", "ink": "1b140b", "accent": "b08a2c", "glow": "ffc84a", "far": "e6d5a4", "sky": "ead9a8", "haze": 80.0, "lift": 0.06},
}
