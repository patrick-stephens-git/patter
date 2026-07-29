import SwiftUI
import SwiftData

struct SidebarView: View {
    @Query(sort: \Transcript.createdAt, order: .reverse) private var transcripts: [Transcript]
    @Environment(\.modelContext) private var modelContext
    @Binding var selection: Transcript?

    var body: some View {
        List(selection: $selection) {
            Button {
                selection = nil
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "plus")
                    Text("New Recording")
                        .lineLimit(1)
                }
            }
            .buttonStyle(.plain)

            ForEach(transcripts) { transcript in
                VStack(alignment: .leading, spacing: 4) {
                    Text(transcript.createdAt, style: .date)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text(transcript.text)
                        .lineLimit(1)
                }
                .tag(transcript)
                .contextMenu {
                    Button("Delete", role: .destructive) {
                        delete(transcript)
                    }
                }
            }
        }
        .navigationTitle("Transcripts")
    }

    private func delete(_ transcript: Transcript) {
        if selection?.id == transcript.id {
            selection = nil
        }
        modelContext.delete(transcript)
        try? modelContext.save()
    }
}
