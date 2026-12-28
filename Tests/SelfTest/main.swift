import Foundation

func expect(
    _ actual: ClickDecision,
    _ expected: ClickDecision,
    _ message: String
) {
    guard actual == expected else {
        fputs("Échec : \(message)\n", stderr)
        exit(1)
    }
}

do {
    var guarder = RightClickDebouncer(cooldown: 1)
    expect(guarder.decide(phase: .buttonDown, at: 10), .allow, "premier appui")
    expect(guarder.decide(phase: .buttonUp, at: 10.1), .allow, "premier relâchement")
    expect(guarder.decide(phase: .buttonDown, at: 10.2), .suppress, "appui parasite")
    expect(guarder.decide(phase: .buttonUp, at: 10.3), .suppress, "relâchement parasite")
    expect(guarder.decide(phase: .buttonDown, at: 11), .allow, "appui après le délai")
    expect(guarder.decide(phase: .buttonUp, at: 11.1), .allow, "relâchement après le délai")
}

do {
    var guarder = RightClickDebouncer(cooldown: 1)
    expect(guarder.decide(phase: .buttonDown, at: 10), .allow, "appui long")
    expect(guarder.decide(phase: .buttonUp, at: 12), .allow, "relâchement d’un appui long")
}

do {
    var guarder = RightClickDebouncer(cooldown: 1)
    expect(guarder.decide(phase: .buttonDown, at: 10), .allow, "appui avant remise à zéro")
    expect(guarder.decide(phase: .buttonUp, at: 10.1), .allow, "relâchement avant remise à zéro")
    guarder.reset()
    expect(guarder.decide(phase: .buttonDown, at: 10.2), .allow, "appui après remise à zéro")
}

print("Tous les scénarios de filtrage sont valides.")
