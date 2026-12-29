// X-Seti - Dec 2026 - SmartLife Controller: tidier names for the Tap-to-Run buttons
//#this belongs in contents/code/names.js - Version: 1
.pragma library
// The app names a button made from a lamp like this:  "Keith Lamp"Switch:ON...   Shown as: Keith Lamp On
function tidy(name) {
    var n = name.replace(/\u00a0/g, " ").replace(/\s*Brightness\s*\+\s*\d+\s*%/i, " Brighter").replace(/\s*(Darkness|Brightness)\s*-\s*\d+\s*%/i, " Dimmer").trim()
    var m = n.match(/^"?(.*?)"\s*Switch\s*\d*\s*:\s*(ON|OFF)\W*$/i)
    if (!m) return n.replace(/^"|"$/g, "")
    var base = m[1].trim()
    return /\b(on|off)$/i.test(base) ? base : base + (m[2].toLowerCase() === "on" ? " On" : " Off")
}
