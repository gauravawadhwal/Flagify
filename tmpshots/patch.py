import re
def sub(p,a,b):
    s=open(p).read(); assert a in s,(p,a); open(p,'w').write(s.replace(a,b,1))
sub('Flagify/Game/MapQuizModel.swift','import Foundation\n','import Foundation\nlet demoSlow = Double(ProcessInfo.processInfo.environment["DEMO_SLOW"] ?? "1")!\n')
s=open('Flagify/Game/MapQuizModel.swift').read()
open('Flagify/Game/MapQuizModel.swift','w').write(s+'''
let perfFile = fopen(NSTemporaryDirectory() + "perf.txt", "a")
func perf(_ format: String, _ a: Double, _ b: CGFloat) { fputs(String(format: format, a, Double(b)) + "\\n", perfFile); fflush(perfFile) }
''')
sub('Flagify/Views/MapCamera.swift','duration = 0.8 + 0.5 * Self.distance(from, to)','duration = (0.8 + 0.5 * Self.distance(from, to)) * demoSlow')
sub('Flagify/Views/MapQuizView.swift','                .buttonStyle(.plain)\n                .allowsHitTesting','                .buttonStyle(.plain)\n                .accessibilityIdentifier(country == model.target ? "right" : "wrong")\n                .allowsHitTesting')
p='Flagify/Views/ContinentMapView.swift'
sub(p,'Canvas { context, _ in drawContinent(in: context, camera: camera, size: size) }','''Canvas { context, _ in
                let t = CACurrentMediaTime(); drawContinent(in: context, camera: camera, size: size)
                perf("COUNT land %.2f %.1f", (CACurrentMediaTime() - t) * 1000, camera.zoom) }''')
sub(p,'''                    drawNames(labels, in: context, camera: camera, settled: settled, size: size)
''','''                    let t = CACurrentMediaTime(); drawNames(labels, in: context, camera: camera, settled: settled, size: size)
                    perf("COUNT names %.2f %.1f", (CACurrentMediaTime() - t) * 1000, camera.zoom)
''')
sub('project.yml','        - FlagifyTests\n','        - FlagifyTests\n        - FlagifyUITests\n')
s=open('project.yml').read()
open('project.yml','w').write(s.rstrip()+'''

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
''')
