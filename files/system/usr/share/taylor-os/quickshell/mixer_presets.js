// Equalizer presets for her Mixer window, organised by game (her brief: "Presets open as a searchable list organized
// by game"). THESE CURVES ARE MADE-UP PLACEHOLDERS, copied from the design preview: starting points, not tuned or
// measured for any game. Gains in dB for the ten bands at 32, 64, 125, 250, 500, 1k, 2k, 4k, 8k and 16k Hz (all Bell,
// width Q 1.4). "match": the window class(es) of the game, for Game's "Follow the game" (Steam games under Proton
// show as steam_app_<the game's Steam id>).
.pragma library

var made_up = "Made-up starting points from the design preview, not tuned for these games yet.";
var from_sonar = "Game, music, chat and mic presets copied from SteelSeries Sonar on your Windows drive.";

// Her own copy of SteelSeries Sonar's presets (2026-12-03, her ask: "cant you just copy steel series's presets for me?"):
// ~/.config/taylor-os/eq-presets.json, made on her PC from her Windows install; it is SteelSeries' work, so it is never
// in this image. Each item: name, bands (ten { t, f, g, q }: t 0 Bell, 1 Low shelf, 2 High shelf, 3 Low cut, 4 High
// cut), match, for (the channel it was made for). MixerFx hands the file over with setExtra(); its presets come first,
// and a built-in one with the same name is hidden.
var extra = [];
function setExtra(groupsIn) { extra = Array.isArray(groupsIn) ? groupsIn : []; }
function hasExtra() { return extra.length > 0; }
function all() {
    if (!extra.length) return groups;
    var names = {};
    for (var i = 0; i < extra.length; i++) for (var j = 0; j < extra[i].items.length; j++) names[extra[i].items[j].name] = true;
    var out = extra.slice();
    for (var a = 0; a < groups.length; a++) {
        var items = groups[a].items.filter(function (p) { return !names[p.name]; });
        if (items.length) out.push({ group: "Built in: " + groups[a].group.toLowerCase(), items: items });
    }
    return out;
}

var groups = [
    { group: "Games", items: [
        { name: "Deadlock", gains: [-4, -3, -1, 0, 1, 2, 4, 6, 3, 1], match: ["steam_app_1422450", "deadlock", "citadel"] },
        { name: "MTG Arena", gains: [1, 1, 0, 0, 0, 1, 2, 1, 1, 0], match: ["steam_app_2141910", "mtga"] },
        { name: "Footsteps", gains: [-6, -4, -2, 0, 1, 2, 5, 7, 3, 0], match: [] }
    ] },
    { group: "Everyday", items: [
        { name: "Flat", gains: [0, 0, 0, 0, 0, 0, 0, 0, 0, 0], match: [] },
        { name: "Bass boost", gains: [7, 6, 4, 2, 0, 0, 0, 0, 0, 0], match: [] },
        { name: "Music", gains: [3, 2, 1, 0, -1, 0, 1, 2, 3, 2], match: [] },
        { name: "Movie", gains: [4, 3, 1, 0, 0, 2, 3, 1, 1, 2], match: [] },
        { name: "Voice clarity", gains: [-5, -4, -2, 1, 3, 4, 4, 2, 0, -2], match: [] },
        { name: "Warm", gains: [3, 3, 2, 1, 0, -1, -1, -2, -3, -4], match: [] }
    ] }
];

function find(name) {
    var G = all();
    for (var i = 0; i < G.length; i++)
        for (var j = 0; j < G[i].items.length; j++)
            if (G[i].items[j].name === name) return G[i].items[j];
    return null;
}

// the preset whose game owns this window class / title ("" when none)
function forWindow(appId, title) {
    var a = String(appId || "").toLowerCase(), t = String(title || "").toLowerCase();
    var groups = all();
    for (var i = 0; i < groups.length; i++)
        for (var j = 0; j < groups[i].items.length; j++) {
            var m = groups[i].items[j].match || [];
            for (var k = 0; k < m.length; k++)
                if (a === m[k] || (m[k].indexOf("steam_app_") !== 0 && (a.indexOf(m[k]) >= 0 || t.indexOf(m[k]) >= 0)))
                    return groups[i].items[j].name;
        }
    return "";
}
