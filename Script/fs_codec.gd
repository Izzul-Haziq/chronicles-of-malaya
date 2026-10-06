class_name FsCodec

static func to_value(v) -> Dictionary:
	match typeof(v):
		TYPE_NIL:    return {"nullValue": null}
		TYPE_BOOL:   return {"booleanValue": v}
		TYPE_INT:    return {"integerValue": str(v)}      # must be a string
		TYPE_FLOAT:  return {"doubleValue": v}
		TYPE_STRING: return {"stringValue": v}
		TYPE_ARRAY:
			var vals := []
			for x in v:
				vals.append(to_value(x))
			return {"arrayValue": {"values": vals}}
		TYPE_DICTIONARY:
			return {"mapValue": {"fields": to_fields(v)}}
	push_error("FsCodec: unsupported type %d" % typeof(v))
	return {"nullValue": null}

static func to_fields(d: Dictionary) -> Dictionary:
	var out := {}
	for k in d:
		out[k] = to_value(d[k])
	return out

static func from_value(v: Dictionary):
	if v.has("stringValue"):  return v.stringValue
	if v.has("integerValue"): return int(v.integerValue)
	if v.has("doubleValue"):  return v.doubleValue
	if v.has("booleanValue"): return v.booleanValue
	if v.has("nullValue"):    return null
	if v.has("arrayValue"):
		var arr := []
		for x in v.arrayValue.get("values", []):
			arr.append(from_value(x))
		return arr
	if v.has("mapValue"):
		return from_fields(v.mapValue.get("fields", {}))
	if v.has("timestampValue"): return v.timestampValue    # ISO string like "2026-10-05T08:30:12.123456Z"
	return null

static func from_fields(f: Dictionary) -> Dictionary:
	var out := {}
	for k in f:
		out[k] = from_value(f[k])
	return out

# adapt a plugin FirestoreDocument into a plain dict
static func doc_to_dict(doc) -> Dictionary:
	var out := {}
	for key in doc.keys():
		out[key] = doc.get_value(key)
	return out
