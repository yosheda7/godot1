extends RefCounted
class_name InheritanceCodex

# THE HOLLOW TIDE — canonical first-pass legacy registry.
# Each Shore memory restores a real combat technique and a piece of history.
const LEGACIES: Array[Dictionary] = [
    {
        "id": "flow",
        "title": "THE SHORE WARDENS",
        "skill": "TIDE STEP",
        "input": "SHIFT",
        "memory_name": "The Retreating Current",
        "discovery_message": "THE SHORE WARDENS — TIDE STEP inherited.",
        "origin": "Before the Great Recession, the Shore Wardens guided refugees across the tidal flats. They learned to move with the retreating sea rather than fight it.",
        "truth": "Their final order was to abandon the outer villages so a chosen few could reach safety. The Wardens called it necessary. The villages called it betrayal.",
        "mechanic": "Unlocks the existing directional dash. The dash is a short, committed burst with its established brief invulnerability window.",
        "theme": "Survival through movement; the cost of choosing who gets saved."
    },
    {
        "id": "break",
        "title": "THE BELLWRIGHTS",
        "skill": "BELLBREAKER",
        "input": "K",
        "memory_name": "The Unstruck Bell",
        "discovery_message": "THE BELLWRIGHTS — BELLBREAKER inherited.",
        "origin": "The Bellwrights forged resonant weapons and great warning bells. They believed a prison made from memory could only be opened by breaking the note that held it together.",
        "truth": "They built the locks beneath the royal court before later claiming they had only tried to destroy them. Their rebellion began after their craft had already helped create the prison.",
        "mechanic": "Unlocks the existing heavy ground strike and aerial down strike. Heavy attacks can interrupt a light enemy wind-up; the aerial strike can bounce the player from a successful hit.",
        "theme": "Liberation through destruction; whether a maker can escape responsibility for what they made."
    },
    {
        "id": "echo",
        "title": "THE FIRST WITNESSES",
        "skill": "ECHO WAVE",
        "input": "L",
        "memory_name": "The Witness Beneath the Salt",
        "discovery_message": "THE FIRST WITNESSES — ECHO WAVE inherited.",
        "origin": "The First Witnesses listened to memories trapped in water, stone, and living minds. They could send a memory outward as a resonant wave.",
        "truth": "They did not preserve memories without changing them. Every retelling bent the original, and the Witnesses hid this flaw because the kingdom depended on their testimony.",
        "mechanic": "Unlocks the existing energy-consuming Echo attack. Its combat cost, range, damage, and knockback remain unchanged in this first slice.",
        "theme": "Truth and memory; remembering is not the same as knowing."
    }
]


static func get_legacy(index: int) -> Dictionary:
    if index < 0 or index >= LEGACIES.size():
        return {}
    return LEGACIES[index]


static func get_legacy_count() -> int:
    return LEGACIES.size()
