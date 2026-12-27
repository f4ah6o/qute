///|
#borrow(path)
extern "C" fn c_read_file(path : Bytes, len : Int) -> Bytes = "qute_read_file"

///|
#borrow(path, data)
extern "C" fn c_write_file(
  path : Bytes,
  path_len : Int,
  data : Bytes,
  data_len : Int,
) -> Int = "qute_write_file"

///|
#borrow(path)
extern "C" fn c_mkdir_p(path : Bytes, len : Int) -> Int = "qute_mkdir_p"

///|
extern "C" fn c_exit(code : Int) -> Unit = "qute_exit"

///|
fn read_text(path : String) -> Result[String, String] {
  let pb = @utf8.encode(path)
  let raw = c_read_file(pb, pb.length())
  if raw.length() == 0 {
    return Err("failed to read file (or empty): " + path)
  }
  try {
    Ok(@utf8.decode(raw))
  } catch {
    _ => Err("invalid UTF-8 in file: " + path)
  }
}

///|
fn write_text(path : String, content : String) -> Result[Unit, String] {
  let pb = @utf8.encode(path)
  let db = @utf8.encode(content)
  if c_write_file(pb, pb.length(), db, db.length()) == 0 {
    Ok(())
  } else {
    Err("failed to write file: " + path)
  }
}

///|
fn ensure_dir(path : String) -> Result[Unit, String] {
  let pb = @utf8.encode(path)
  if c_mkdir_p(pb, pb.length()) == 0 {
    Ok(())
  } else {
    Err("failed to create directory: " + path)
  }
}

///|
fn fail_exit(msg : String) -> Unit {
  println("qute error: " + msg)
  c_exit(1)
}

///|
fn main {
  let args = @env.args()
  if args.length() < 2 {
    fail_exit("usage: qute <validate|compile|profile> ...")
    return
  }
  match args[1] {
    "validate" => {
      if args.length() != 3 {
        fail_exit("usage: qute validate <ir.json>")
        return
      }
      let raw = match read_text(args[2]) {
        Ok(s) => s
        Err(e) => {
          fail_exit(e)
          return
        }
      }
      match @ir.parse_ir_module(raw) {
        Ok(m) => println(@ir.emit_ir_module_json(m))
        Err(e) => fail_exit(e)
      }
    }
    "compile" => {
      if args.length() != 4 {
        fail_exit("usage: qute compile <ir.json> <out-dir>")
        return
      }
      let raw = match read_text(args[2]) {
        Ok(s) => s
        Err(e) => {
          fail_exit(e)
          return
        }
      }
      let m = match @ir.parse_ir_module(raw) {
        Ok(v) => v
        Err(e) => {
          fail_exit(e)
          return
        }
      }
      let out_dir = args[3]
      match ensure_dir(out_dir) {
        Ok(_) => ()
        Err(e) => {
          fail_exit(e)
          return
        }
      }
      let res = @verifier.verify_module(m)
      let c_src = @codegen.emit_c11(m, res.verified)
      let sel_json = @codegen.emit_selection_json(m, res)
      let man_json = @codegen.emit_manifest_json(m, res)
      match write_text(out_dir + "/generated.c", c_src) {
        Ok(_) => ()
        Err(e) => {
          fail_exit(e)
          return
        }
      }
      match write_text(out_dir + "/selection.json", sel_json) {
        Ok(_) => ()
        Err(e) => {
          fail_exit(e)
          return
        }
      }
      match write_text(out_dir + "/manifest.json", man_json) {
        Ok(_) => ()
        Err(e) => {
          fail_exit(e)
          return
        }
      }
      println(
        "qute compile OK: compiled=" +
        res.verified.length().to_string() +
        "/" +
        res.selections.length().to_string(),
      )
    }
    "profile" => {
      if args.length() != 5 {
        fail_exit("usage: qute profile <ir.json> <profile.json> <out.json>")
        return
      }
      let ir_raw = match read_text(args[2]) {
        Ok(s) => s
        Err(e) => {
          fail_exit(e)
          return
        }
      }
      let prof_raw = match read_text(args[3]) {
        Ok(s) => s
        Err(e) => {
          fail_exit(e)
          return
        }
      }
      let m = match @ir.parse_ir_module(ir_raw) {
        Ok(v) => v
        Err(e) => {
          fail_exit(e)
          return
        }
      }
      let p = match @profile.parse_profile(prof_raw) {
        Ok(v) => v
        Err(e) => {
          fail_exit(e)
          return
        }
      }
      let report = @profile.aggregate_p0_report(m, p)
      match write_text(args[4], report) {
        Ok(_) => println("qute profile OK: " + p.workload + " (" + p.status + ")")
        Err(e) => fail_exit(e)
      }
    }
    other => fail_exit("unknown subcommand: " + other)
  }
}
