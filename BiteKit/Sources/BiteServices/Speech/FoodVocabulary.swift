/// Food words the speech recogniser is told to expect, so dishes it rarely hears, like "roti",
/// aren't heard as similar-sounding words.
enum FoodVocabulary {
    static let words: [String] = [
        // Breads
        "roti", "rotis", "chapati", "chapatis", "phulka", "paratha", "parathas", "aloo paratha",
        "naan", "kulcha", "puri", "bhatura", "thepla",
        // Rice and grains
        "rice", "jeera rice", "biryani", "pulao", "khichdi", "poha", "upma", "dalia", "oats",
        "quinoa",
        // Lentils and curries
        "dal", "dal makhani", "dal tadka", "rajma", "chole", "chana", "sambar", "rasam", "kadhi",
        "paneer", "palak paneer", "paneer butter masala", "butter chicken", "chicken curry",
        "egg curry", "fish curry", "mutton curry", "sabzi", "aloo gobi", "bhindi", "baingan bharta",
        "raita", "curd", "dahi",
        // South Indian
        "idli", "idlis", "dosa", "dosas", "masala dosa", "vada", "uttapam", "appam", "pongal",
        "chutney",
        // Snacks and street food
        "samosa", "samosas", "pakora", "pakoras", "dhokla", "kachori", "pav bhaji", "vada pav",
        "pani puri", "bhel puri", "momos", "maggi",
        // Drinks and sweets
        "chai", "lassi", "chaas", "buttermilk", "filter coffee", "gulab jamun", "jalebi", "halwa",
        "kheer", "ladoo", "barfi",
        // Everyday foods
        "omelette", "boiled egg", "toast", "sandwich", "salad", "sprouts", "makhana", "almonds",
        "banana", "apple",
    ]
}
