import BiteDesignSystem
import BiteDomain
import SwiftUI

/// Where a nutrition value came from (PRD CON-7), in words with a supporting symbol.
struct ProvenanceBadge: View {
    let provenance: Provenance

    var body: some View {
        switch provenance {
        case .label: BiteBadge(Text(.provenanceLabel), systemImage: "doc.text.viewfinder")
        case .database: BiteBadge(Text(.provenanceDatabase), systemImage: "barcode")
        case .estimate: BiteBadge(Text(.provenanceEstimate), systemImage: "sparkles")
        case .modelEstimate: BiteBadge(Text(.provenanceModelEstimate), systemImage: "sparkles")
        case .user: BiteBadge(Text(.provenanceUser), systemImage: "person.fill")
        }
    }
}

#Preview("Light", traits: .sizeThatFitsLayout) {
    ProvenancePreview()
}

#Preview("Dark", traits: .sizeThatFitsLayout) {
    ProvenancePreview()
        .preferredColorScheme(.dark)
}

#Preview("AX5", traits: .sizeThatFitsLayout) {
    ProvenancePreview()
        .dynamicTypeSize(.accessibility5)
}

private struct ProvenancePreview: View {
    var body: some View {
        VStack(alignment: .leading, spacing: BiteSpacing.small) {
            ForEach(Provenance.allCases, id: \.self) { ProvenanceBadge(provenance: $0) }
        }
        .padding(BiteSpacing.large)
        .background(.biteSurface)
    }
}
