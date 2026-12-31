class_name Preloader extends RefCounted
# Паралельне завантаження важких ресурсів, поки екран завантаження живий.
var paths: Array[String] = []
var kept := []          # тримаємо посилання, поки світ не збереться
var failed: Array[String] = []

func add(p: String) -> void:
	if p != "" and not paths.has(p) and ResourceLoader.exists(p): paths.append(p)

func add_dir(dir: String, ext: Array, deep := false) -> void:
	var d := DirAccess.open(dir)
	if d == null: return
	for f in d.get_files():
		var n := f.trim_suffix(".import").trim_suffix(".remap")
		if ext.has(n.get_extension()): add(dir.path_join(n))
	if deep:
		for s in d.get_directories(): add_dir(dir.path_join(s), ext, true)

func run(tree: SceneTree, on_progress: Callable) -> void:
	var wait: Array[String] = []
	for p in paths:
		if ResourceLoader.load_threaded_request(p, "", false) == OK: wait.append(p)
		else: failed.append(p)
	var total := maxi(wait.size(), 1)
	while not wait.is_empty():
		var i := wait.size() - 1
		var got := false
		while i >= 0:
			var st := ResourceLoader.load_threaded_get_status(wait[i])
			if st == ResourceLoader.THREAD_LOAD_LOADED:
				kept.append(ResourceLoader.load_threaded_get(wait[i]))
				wait.remove_at(i)
				got = true
			elif st != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
				failed.append(wait[i])
				wait.remove_at(i)
			i -= 1
		on_progress.call(1.0 - float(wait.size()) / total)
		await tree.process_frame
	if not failed.is_empty(): push_warning("не завантажилось: " + str(failed))
