import Foundation // Needed for signup role constants and role-card content models.

enum SignupRoleOption: String, CaseIterable, Identifiable { // Canonical role options for role step and learn-more cards.
    case noRole = "No Role"
    case brand = "Brand"
    case designer = "Designer"
    case stylist = "Stylist"
    case model = "Model"
    case illustrator = "Illustrator"
    case writer = "Writer"

    var id: String { rawValue }

    var backendValue: String {
        switch self {
        case .noRole: return "no_role"
        case .brand: return "brand"
        case .designer: return "designer"
        case .stylist: return "stylist"
        case .model: return "model"
        case .illustrator: return "illustrator"
        case .writer: return "writer"
        }
    }

    static func fromBackendValue(_ raw: String) -> SignupRoleOption? {
        allCases.first(where: { $0.backendValue == raw })
    }

    var description: String {
        switch self {
        case .noRole:
            return "Choose this if you're exploring for now. You can still discover creators, save inspiration, and update your role later."
        case .brand:
            return "For fashion labels, boutiques, and product teams looking to collaborate, hire talent, and showcase campaigns or drops."
        case .designer:
            return "For people designing garments, collections, or concepts who want to present work, connect with teams, and grow visibility."
        case .stylist:
            return "For stylists curating complete looks for shoots, events, and clients while building relationships with brands and creators."
        case .model:
            return "For models sharing portfolio-ready work, collaborating on shoots, and connecting with agencies, brands, and creative teams."
        case .illustrator:
            return "For illustrators creating fashion sketches, concept art, and visual storytelling that supports brands, designers, and media."
        case .writer:
            return "For writers covering fashion culture, trends, and narratives through editorials, campaign copy, and brand storytelling."
        }
    }
}
