
def sub(p,a,b):
    s=open(p).read(); assert a in s,(p,a); open(p,'w').write(s.replace(a,b,1))
sub('Flagify/Game/MapQuizModel.swift','        queue = pool.shuffled()\n',"""        queue = pool.shuffled()
        for code in (ProcessInfo.processInfo.environment["DEMO_FIRST"] ?? "").split(separator: ",").reversed() {
            if let i = queue.firstIndex(where: { $0.code == code }) { queue.insert(queue.remove(at: i), at: 0) }
        }
""")
sub('Flagify/Views/MapQuizView.swift','                .buttonStyle(.plain)\n                .allowsHitTesting','                .buttonStyle(.plain)\n                .accessibilityIdentifier(country == model.target ? "right" : "wrong")\n                .allowsHitTesting')
sub('project.yml','        - FlagifyTests\n','        - FlagifyTests\n        - FlagifyUITests\n')
s=open('project.yml').read()
open('project.yml','w').write(s.rstrip()+"""

  FlagifyUITests:
    type: bundle.ui-testing
    platform: iOS
    sources:
      - path: tmpshots/Atlas.swift
      - path: Flagify/Resources/MapShapes.json
        buildPhase: resources
    dependencies:
      - target: Flagify
    settings:
      base:
        PRODUCT_BUNDLE_IDENTIFIER: com.glabs.FlagifyUITests
        GENERATE_INFOPLIST_FILE: YES
""")
