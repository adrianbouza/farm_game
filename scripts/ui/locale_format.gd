class_name LocaleFormat
extends RefCounted
## v5 (10.2): numbers, money and dates in the form of the chosen language.

## Thousands separator, decimal separator, date order per language.
const FORMS := {
	"en": [",", ".", "mdy"], "es": [".", ",", "dmy"], "fr": [" ", ",", "dmy"],
	"de": [".", ",", "dmy"], "pt": [".", ",", "dmy"], "it": [".", ",", "dmy"],
}


static func language() -> String:
	var code := TranslationServer.get_locale().substr(0, 2)
	if TranslationServer.pseudolocalization_enabled:
		code = "en"
	return code if FORMS.has(code) else "en"


## 1234567 -> "1,234,567" (or "1.234.567", "1 234 567").
static func number(v: int) -> String:
	var sep: String = FORMS[language()][0]
	var digits := str(absi(v))
	var out := ""
	while digits.length() > 3:
		out = sep + digits.substr(digits.length() - 3) + out
		digits = digits.substr(0, digits.length() - 3)
	return ("-" if v < 0 else "") + digits + out


## 1.5 -> "1.5" or "1,5".
static func decimal(v: float, places: int = 1) -> String:
	var text := String.num(v, places)
	if places > 0 and not text.contains("."):
		text += "." + "0".repeat(places)
	return text.replace(".", FORMS[language()][1])


static func date(unix: int) -> String:
	var d := Time.get_date_dict_from_unix_time(unix)
	if FORMS[language()][2] == "mdy":
		return "%d/%d/%d" % [int(d["month"]), int(d["day"]), int(d["year"])]
	return "%d/%d/%d" % [int(d["day"]), int(d["month"]), int(d["year"])]
