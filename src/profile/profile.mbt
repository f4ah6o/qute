///|
#derive(Debug, Eq)
pub(all) struct ProfileSample {
  function_path : Array[Int]
  calls : Int64
  self_time_ns : Int64
  guard_hits : Int64
  guard_misses : Int64
}

///|
#derive(Debug, Eq)
pub(all) struct WorkloadProfile {
  schema : String
  workload : String
  status : String
  note : String
  baseline_self_time_ns : Int64
  samples : Array[ProfileSample]
}

///|
fn parse_non_neg_i64(obj : Map[String, Json], key : String) -> Result[Int64, String] {
  match obj.get(key) {
    Some(Number(n, ..)) =>
      if n.trunc() == n && n >= 0.0 {
        Ok(n.to_int64())
      } else {
        Err("field '" + key + "' must be a non-negative integer")
      }
    _ => Err("missing or non-numeric field '" + key + "'")
  }
}

///|
pub fn parse_profile(input : String) -> Result[WorkloadProfile, String] {
  let parsed = try {
    @json.parse(input)
  } catch {
    e => return Err("malformed profile JSON: " + e.to_string())
  }
  match parsed {
    Object(obj) => {
      let schema = match obj.get("schema") {
        Some(String("qute.profile.v1")) => "qute.profile.v1"
        _ => return Err("unsupported or missing profile schema (expected qute.profile.v1)")
      }
      let workload = match obj.get("workload") {
        Some(String(s)) =>
          if s.length() == 0 {
            return Err("empty workload name")
          } else {
            s
          }
        _ => return Err("missing workload")
      }
      let status = match obj.get("status") {
        Some(String("MEASURED")) => "MEASURED"
        Some(String("NOT_RUN")) => "NOT_RUN"
        _ => return Err("status must be 'MEASURED' or 'NOT_RUN'")
      }
      let note = match obj.get("note") {
        Some(String(s)) => s
        _ => ""
      }
      let baseline_self_time_ns = match parse_non_neg_i64(obj, "baseline_self_time_ns") {
        Ok(v) => v
        Err(e) => return Err(e)
      }
      let samples : Array[ProfileSample] = []
      match obj.get("samples") {
        Some(Array(arr)) =>
          for i = 0; i < arr.length(); i = i + 1 {
            match arr[i] {
              Object(sobj) => {
                let path : Array[Int] = []
                match sobj.get("function_path") {
                  Some(Array(parr)) => {
                    if parr.length() == 0 {
                      return Err("empty function_path in sample")
                    }
                    for k = 0; k < parr.length(); k = k + 1 {
                      match parr[k] {
                        Number(n, ..) =>
                          if n.trunc() == n && n >= 0.0 && n <= 2147483647.0 {
                            path.push(n.to_int64().to_int())
                          } else {
                            return Err("invalid function_path index")
                          }
                        _ => return Err("non-numeric function_path index")
                      }
                    }
                  }
                  _ => return Err("missing function_path in sample")
                }
                let calls = match parse_non_neg_i64(sobj, "calls") {
                  Ok(v) => v
                  Err(e) => return Err(e)
                }
                let self_time_ns = match parse_non_neg_i64(sobj, "self_time_ns") {
                  Ok(v) => v
                  Err(e) => return Err(e)
                }
                let guard_hits = match parse_non_neg_i64(sobj, "guard_hits") {
                  Ok(v) => v
                  Err(e) => return Err(e)
                }
                let guard_misses = match parse_non_neg_i64(sobj, "guard_misses") {
                  Ok(v) => v
                  Err(e) => return Err(e)
                }
                samples.push({
                  function_path: path,
                  calls,
                  self_time_ns,
                  guard_hits,
                  guard_misses,
                })
              }
              _ => return Err("sample must be an object")
            }
          }
        _ => return Err("missing 'samples' array")
      }
      Ok({
        schema,
        workload,
        status,
        note,
        baseline_self_time_ns,
        samples,
      })
    }
    _ => Err("profile root must be a JSON object")
  }
}

///|
fn jstr(s : String) -> String {
  Json::string(s).stringify()
}

///|
pub fn aggregate_p0_report(
  m : @ir.IrModule,
  prof : WorkloadProfile,
) -> String {
  let ver = @verifier.verify_module(m)
  let sel_map : Map[String, @verifier.SelectionEntry] = Map([])
  let reason_counts : Map[String, Int] = Map([])
  for i = 0; i < ver.selections.length(); i = i + 1 {
    let e = ver.selections[i]
    sel_map.set(@ir.format_function_path(e.function_path), e)
    if !e.eligible {
      let cur = match reason_counts.get(e.reason) {
        Some(c) => c
        None => 0
      }
      reason_counts.set(e.reason, cur + 1)
    }
  }

  let sorted = prof.samples.copy()
  sorted.sort_by(fn(a, b) {
    if b.self_time_ns != a.self_time_ns {
      b.self_time_ns.compare(a.self_time_ns)
    } else {
      @ir.format_function_path(a.function_path).compare(
        @ir.format_function_path(b.function_path),
      )
    }
  })

  let mut eligible_time_ns : Int64 = 0L
  let mut total_guard_hits : Int64 = 0L
  let mut total_guard_misses : Int64 = 0L
  for i = 0; i < sorted.length(); i = i + 1 {
    let s = sorted[i]
    let key = @ir.format_function_path(s.function_path)
    match sel_map.get(key) {
      Some(e) =>
        if e.eligible {
          eligible_time_ns = eligible_time_ns + s.self_time_ns
          total_guard_hits = total_guard_hits + s.guard_hits
          total_guard_misses = total_guard_misses + s.guard_misses
        }
      None => ()
    }
  }

  let total_fns = ver.selections.length()
  let eligible_fns = ver.verified.length()
  let eligible_fn_rate = if total_fns == 0 {
    0.0
  } else {
    eligible_fns.to_double() / total_fns.to_double()
  }
  let eligible_time_rate = if prof.baseline_self_time_ns == 0L {
    0.0
  } else {
    eligible_time_ns.to_double() / prof.baseline_self_time_ns.to_double()
  }
  let guard_total = total_guard_hits + total_guard_misses
  let guard_hit_rate = if guard_total == 0L {
    0.0
  } else {
    total_guard_hits.to_double() / guard_total.to_double()
  }

  let reasons : Array[(String, Int)] = []
  reason_counts.each(fn(k, v) { reasons.push((k, v)) })
  reasons.sort_by(fn(a, b) {
    if b.1 != a.1 {
      b.1.compare(a.1)
    } else {
      a.0.compare(b.0)
    }
  })

  let top_limit = if sorted.length() < 20 { sorted.length() } else { 20 }
  let sb = StringBuilder()
  sb.write_string("{\n")
  sb.write_string("  \"schema\": \"qute.p0_report.v1\",\n")
  sb.write_string("  \"workload\": " + jstr(prof.workload) + ",\n")
  sb.write_string("  \"status\": " + jstr(prof.status) + ",\n")
  sb.write_string("  \"note\": " + jstr(prof.note) + ",\n")
  sb.write_string("  \"bytecode_sha256\": " + jstr(m.provenance.bytecode_sha256) + ",\n")
  sb.write_string("  \"baseline_self_time_ns\": " + prof.baseline_self_time_ns.to_string() + ",\n")
  sb.write_string("  \"total_functions\": " + total_fns.to_string() + ",\n")
  sb.write_string("  \"eligible_functions\": " + eligible_fns.to_string() + ",\n")
  sb.write_string("  \"eligible_function_rate\": " + eligible_fn_rate.to_string() + ",\n")
  sb.write_string("  \"eligible_time_rate\": " + eligible_time_rate.to_string() + ",\n")
  sb.write_string("  \"type_guard_hit_rate\": " + guard_hit_rate.to_string() + ",\n")
  sb.write_string("  \"hot_top20\": [\n")
  for i = 0; i < top_limit; i = i + 1 {
    let s = sorted[i]
    let key = @ir.format_function_path(s.function_path)
    let (elig, reason) = match sel_map.get(key) {
      Some(e) => (e.eligible, e.reason)
      None => (false, "not_in_ir")
    }
    sb.write_string("    {")
    sb.write_string("\"function_path\": " + key + ", ")
    sb.write_string("\"self_time_ns\": " + s.self_time_ns.to_string() + ", ")
    sb.write_string("\"calls\": " + s.calls.to_string() + ", ")
    sb.write_string("\"guard_hits\": " + s.guard_hits.to_string() + ", ")
    sb.write_string("\"guard_misses\": " + s.guard_misses.to_string() + ", ")
    sb.write_string("\"eligible\": " + elig.to_string() + ", ")
    sb.write_string("\"reason\": " + jstr(reason))
    sb.write_string("}")
    if i + 1 < top_limit {
      sb.write_string(",")
    }
    sb.write_string("\n")
  }
  sb.write_string("  ],\n")
  sb.write_string("  \"exclusion_reasons\": [\n")
  for i = 0; i < reasons.length(); i = i + 1 {
    sb.write_string("    {\"reason\": " + jstr(reasons[i].0) + ", \"count\": " + reasons[i].1.to_string() + "}")
    if i + 1 < reasons.length() {
      sb.write_string(",")
    }
    sb.write_string("\n")
  }
  sb.write_string("  ]\n")
  sb.write_string("}\n")
  sb.to_string()
}
