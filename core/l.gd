class_name L
# Language. English is the default, German the second language. Texts are always written as a pair, so none can go missing.
static var de := false

static func t(en: String, ger: String) -> String:
	return ger if de else en

# Picks from ["English", "Deutsch"] or {"en":…, "de":…}. Plain strings (names, player texts) pass through.
static func p(x: Variant) -> String:
	if x is Array: return str(x[1] if de and x.size() > 1 else x[0]) if not x.is_empty() else ""
	if x is Dictionary: return str(x.get("de" if de else "en", x.get("en", "")))
	return str(x)
