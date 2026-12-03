enum JSON {
    case string(String)
    case number(Number)
    case bool(Bool)
    case null

    case object([KeyValuePairs<String, JSON>])
    case array([JSON])

    struct Number {
        let rawValue: String
    }
}
