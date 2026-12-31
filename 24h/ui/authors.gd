extends RefCounted
# Розбирає assets/LIST.txt: хто автор чого. Спільне для екрана «Автори» й кінцевих титрів.
const PATH := "res://assets/LIST.txt"

static func read() -> Dictionary:
	# {"by": [{"what","who","url","lic"}], "cc0": {"Poly Haven": [назви]}, "other": [рядки]}
	var out := {"by": [], "cc0": [], "other": []}
	if not FileAccess.file_exists(PATH): return out
	var re_url := RegEx.create_from_string("https?://[^\\s;,)]+")
	var lic := "CC BY 4.0"
	var seen := {}
	for raw in FileAccess.get_file_as_string(PATH).split("\n"):
		var s := raw.strip_edges()
		if s == "": continue
		if s.begins_with("res://"):
			var parts := s.trim_prefix("res://assets/").split("/")
			var nm := ""
			if s.begins_with("res://assets/sky/"): nm = parts[-1].get_basename()
			elif parts.size() >= 2: nm = parts[1]
			nm = nm.replace("_", " ")
			if nm != "" and not seen.has(nm):
				seen[nm] = true
				out["cc0"].append(nm)
			continue
		if s.begins_with("=="):
			lic = "CC BY 4.0" if s.contains("CC BY") else ("CC0" if s.contains("CC0") else ("OFL 1.1" if s.contains("OFL") else ""))
			continue
		var i := s.find("автор")
		var u := re_url.search(s)
		if i > 0 and u:
			var who := s.substr(i).trim_prefix("автори").trim_prefix("автор").trim_prefix(":").strip_edges()
			var cut := who.find("http")
			if cut >= 0: who = who.substr(0, cut)
			who = who.strip_edges().trim_suffix(",").trim_suffix("—").strip_edges()
			for tail in [", CC0", ", CC BY 4.0", ", CC BY"]: who = who.trim_suffix(tail)
			if who in ["", "CC0"]:
				out["other"].append(s)
				continue
			var what := s.substr(0, i).strip_edges()
			var c := what.find(": ")
			if c > 0 and c < 60: what = what.substr(c + 2)
			var sc := what.find("; ")
			if sc > 0: what = what.substr(0, sc)
			what = what.trim_suffix(";").trim_suffix(",").trim_suffix(":").strip_edges()
			var l := lic
			if s.contains("CC0"): l = "CC0"
			elif s.contains("OFL"): l = "OFL 1.1"
			elif s.contains("CC BY"): l = "CC BY 4.0"
			if what != "": what = what[0].to_upper() + what.substr(1)
			out["by"].append({"what": what, "who": who, "url": u.get_string().trim_suffix("."), "lic": l})
			continue
		if s.begins_with("Якщо щось") or s.begins_with("Номери й адреси") or s.begins_with("Усе з polyhaven"): continue
		out["other"].append(s)
	return out
