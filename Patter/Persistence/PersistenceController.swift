import Foundation
import SwiftData

enum PersistenceController {
    static func makeModelContainer() -> ModelContainer {
        let schema = Schema([Transcript.self])
        let configuration = ModelConfiguration(schema: schema, url: storeURL)
        do {
            return try ModelContainer(for: schema, configurations: [configuration])
        } catch {
            fatalError("Failed to create SwiftData ModelContainer: \(error)")
        }
    }

    /// An `ModelConfiguration` with no explicit `url:` defaults to a single,
    /// unscoped `default.store` directly inside `~/Library/Application
    /// Support/` — not namespaced by bundle ID like Core Data's default is.
    /// That path is shared by every SwiftData app built on this machine, so
    /// whichever one last opened it can reset or collide with another app's
    /// schema there, silently wiping out previously saved transcripts.
    /// Scoping the store to a bundle-ID subdirectory keeps Patter's data in
    /// its own file.
    private static var storeURL: URL {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let bundleID = Bundle.main.bundleIdentifier ?? "Patter"
        let directory = appSupport.appendingPathComponent(bundleID, isDirectory: true)
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory.appendingPathComponent("Patter.store")
    }
}
