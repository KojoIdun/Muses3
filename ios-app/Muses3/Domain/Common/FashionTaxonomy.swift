import Foundation

struct FashionCategoryGroup: Identifiable {
    let id = UUID()
    let name: String
    let tags: [String]
}

enum FashionTaxonomyData {
    static let allGroups: [FashionCategoryGroup] = [
        FashionCategoryGroup(name: "Streetwear & Urban", tags: ["Streetwear","Sneakerhead","Skatewear","Workwear","Varsity","Luxury Streetwear","Hypebeast","Logomania"]),
        FashionCategoryGroup(name: "Techwear & Outdoor-utility", tags: ["Gorpcore","Techwear","Utilitarian"]),
        FashionCategoryGroup(name: "High fashion & Luxury", tags: ["High Fashion","Runway","Haute Couture","Editorial","Archival Fashion","Quiet Luxury","Old Money Aesthetic"]),
        FashionCategoryGroup(name: "Avant-garde & Conceptual", tags: ["Avant-garde","Deconstructed","Conceptual Fashion","Sculptural Silhouette","Wearable Art"]),
        FashionCategoryGroup(name: "Gothic & Dark", tags: ["Gothic","Gothcore","Romantic Goth","Vamp Romantic","Whimsigoth","Nu-goth","Pastel Goth","Dark Academia"]),
        FashionCategoryGroup(name: "Grunge & Alternative", tags: ["Grunge","Indie Sleaze","Punk","Emo","Office Siren"]),
        FashionCategoryGroup(name: "Cultural", tags: ["Ethnic","Traditional Attire","Eastern Fashion"]),
        FashionCategoryGroup(name: "Gender Expression", tags: ["Genderless","Androgynous"]),
        FashionCategoryGroup(name: "Colorful & Maximalist", tags: ["Colorful","Dopamine Dressing","Maximalist","Colorblocking","Barbiecore","Kidcore","Mob Wife"]),
        FashionCategoryGroup(name: "Minimal & Polished", tags: ["Minimal","Normcore","Clean Girl","Capsule Wardrobe","Tailored Minimalism","Elevated Basics"]),
        FashionCategoryGroup(name: "Athleisure & Sport", tags: ["Athleisure","Pink Pilates Princess","Tenniscore","Sporty chic"]),
        FashionCategoryGroup(name: "Vintage & Nostalgia", tags: ["Vintage","Thrifted","Y2K","Grandpacore"]),
        FashionCategoryGroup(name: "Outspoken", tags: ["Statement Piece","Political Fashion", "Revolutionary"]),
        FashionCategoryGroup(name: "Romantic & Pastoral", tags: ["Cottagecore","Coquette","Balletcore","Fairycore"]),
        FashionCategoryGroup(name: "Preppy & Classic", tags: ["Preppy","Ivy Style","Business Casual"]),
        FashionCategoryGroup(name: "Sustainable & Conscious", tags: ["Sustainable Fashion","Circular Fashion","Upcycled"]),
        FashionCategoryGroup(name: "Formal & Dress codes", tags: ["Black Tie","Cocktail Attire"]),
        FashionCategoryGroup(name: "Seasonal & Event contexts", tags: ["Festival Style","Winter Layering"])
    ]
}
