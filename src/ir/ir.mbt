///|
#derive(Debug, Eq)
pub(all) struct EngineProvenance {
  engine_revision : String
  opcode_table_sha256 : String
  build_flags_sha256 : String
  target_abi : String
  bytecode_sha256 : String
}

///|
#derive(Debug, Eq)
pub(all) struct FunctionFlags {
  is_strict : Bool
  is_constructor : Bool
  is_async : Bool
  is_generator : Bool
  has_arguments : Bool
  has_eval : Bool
  uses_this : Bool
  has_captured_vars : Bool
  has_tdz : Bool
  has_rest_param : Bool
  has_default_param : Bool
}

///|
#derive(Debug, Eq)
pub(all) enum ConstValue {
  I32(Int)
  F64(Double)
  Str(String)
  Other(String)
}

///|
#derive(Debug, Eq)
pub(all) enum Operand {
  IntOp(Int)
  StrOp(String)
}

///|
#derive(Debug, Eq)
pub(all) struct Instruction {
  pc : Int
  op : String
  operands : Array[Operand]
}

///|
#derive(Debug, Eq)
pub(all) struct IrFunction {
  function_path : Array[Int]
  arg_count : Int
  local_count : Int
  flags : FunctionFlags
  constant_pool : Array[ConstValue]
  instructions : Array[Instruction]
}

///|
#derive(Debug, Eq)
pub(all) struct IrModule {
  schema : String
  provenance : EngineProvenance
  functions : Array[IrFunction]
}

///|
pub fn is_valid_sha256_hex(s : String) -> Bool {
  if s.length() != 64 {
    return false
  }
  for ch in s {
    let ok = (ch >= '0' && ch <= '9') || (ch >= 'a' && ch <= 'f')
    if !ok {
      return false
    }
  }
  true
}

///|
pub fn format_function_path(path : Array[Int]) -> String {
  let sb = StringBuilder()
  sb.write_string("[")
  for i = 0; i < path.length(); i = i + 1 {
    if i > 0 {
      sb.write_string(",")
    }
    sb.write_string(path[i].to_string())
  }
  sb.write_string("]")
  sb.to_string()
}

///|
fn req_string(obj : Map[String, Json], key : String) -> Result[String, String] {
  match obj.get(key) {
    Some(String(s)) =>
      if s.length() == 0 {
        Err("field '" + key + "' must be a non-empty string")
      } else {
        Ok(s)
      }
    _ => Err("missing or non-string field '" + key + "'")
  }
}

///|
fn req_sha256(obj : Map[String, Json], key : String) -> Result[String, String] {
  match req_string(obj, key) {
    Err(e) => Err(e)
    Ok(s) =>
      if is_valid_sha256_hex(s) {
        Ok(s)
      } else {
        Err("field '" + key + "' must be a 64-char lowercase hex SHA-256")
      }
  }
}

///|
fn parse_exact_i32(j : Json, ctx : String) -> Result[Int, String] {
  match j {
    Number(n, ..) =>
      if n.trunc() == n && n >= -2147483648.0 && n <= 2147483647.0 {
        Ok(n.to_int64().to_int())
      } else {
        Err(ctx + " must be an exact int32")
      }
    _ => Err(ctx + " must be a number")
  }
}

///|
fn req_non_neg_int(obj : Map[String, Json], key : String) -> Result[Int, String] {
  match obj.get(key) {
    Some(j) =>
      match parse_exact_i32(j, "field '" + key + "'") {
        Err(e) => Err(e)
        Ok(v) =>
          if v < 0 {
            Err("field '" + key + "' must be non-negative")
          } else {
            Ok(v)
          }
      }
    None => Err("missing field '" + key + "'")
  }
}

///|
fn req_bool(obj : Map[String, Json], key : String) -> Result[Bool, String] {
  match obj.get(key) {
    Some(True) => Ok(true)
    Some(False) => Ok(false)
    _ => Err("missing or non-boolean field '" + key + "'")
  }
}

///|
fn parse_flags(j : Json) -> Result[FunctionFlags, String] {
  match j {
    Object(obj) => {
      let is_strict = match req_bool(obj, "is_strict") {
        Ok(v) => v
        Err(e) => return Err(e)
      }
      let is_constructor = match req_bool(obj, "is_constructor") {
        Ok(v) => v
        Err(e) => return Err(e)
      }
      let is_async = match req_bool(obj, "is_async") {
        Ok(v) => v
        Err(e) => return Err(e)
      }
      let is_generator = match req_bool(obj, "is_generator") {
        Ok(v) => v
        Err(e) => return Err(e)
      }
      let has_arguments = match req_bool(obj, "has_arguments") {
        Ok(v) => v
        Err(e) => return Err(e)
      }
      let has_eval = match req_bool(obj, "has_eval") {
        Ok(v) => v
        Err(e) => return Err(e)
      }
      let uses_this = match req_bool(obj, "uses_this") {
        Ok(v) => v
        Err(e) => return Err(e)
      }
      let has_captured_vars = match req_bool(obj, "has_captured_vars") {
        Ok(v) => v
        Err(e) => return Err(e)
      }
      let has_tdz = match req_bool(obj, "has_tdz") {
        Ok(v) => v
        Err(e) => return Err(e)
      }
      let has_rest_param = match req_bool(obj, "has_rest_param") {
        Ok(v) => v
        Err(e) => return Err(e)
      }
      let has_default_param = match req_bool(obj, "has_default_param") {
        Ok(v) => v
        Err(e) => return Err(e)
      }
      Ok({
        is_strict,
        is_constructor,
        is_async,
        is_generator,
        has_arguments,
        has_eval,
        uses_this,
        has_captured_vars,
        has_tdz,
        has_rest_param,
        has_default_param,
      })
    }
    _ => Err("function 'flags' must be an object")
  }
}

///|
fn parse_const_pool(j : Json) -> Result[Array[ConstValue], String] {
  match j {
    Array(items) => {
      let out : Array[ConstValue] = []
      for i = 0; i < items.length(); i = i + 1 {
        match items[i] {
          Object(obj) =>
            match req_string(obj, "type") {
              Err(e) => return Err(e)
              Ok("i32") =>
                match obj.get("value") {
                  Some(vj) =>
                    match parse_exact_i32(vj, "constant_pool[" + i.to_string() + "].value") {
                      Ok(v) => out.push(ConstValue::I32(v))
                      Err(e) => return Err(e)
                    }
                  None => return Err("missing value for i32 constant")
                }
              Ok("f64") =>
                match obj.get("value") {
                  Some(Number(n, ..)) => out.push(ConstValue::F64(n))
                  _ => return Err("missing numeric value for f64 constant")
                }
              Ok("string") =>
                match obj.get("value") {
                  Some(String(s)) => out.push(ConstValue::Str(s))
                  _ => return Err("missing string value for string constant")
                }
              Ok("other") =>
                match obj.get("kind") {
                  Some(String(k)) => out.push(ConstValue::Other(k))
                  _ => out.push(ConstValue::Other("unknown"))
                }
              Ok(other) => return Err("unsupported constant type: " + other)
            }
          _ => return Err("constant_pool entry must be an object")
        }
      }
      Ok(out)
    }
    _ => Err("'constant_pool' must be an array")
  }
}

///|
fn parse_instructions(j : Json) -> Result[Array[Instruction], String] {
  match j {
    Array(items) => {
      let out : Array[Instruction] = []
      let mut prev_pc = -1
      for i = 0; i < items.length(); i = i + 1 {
        match items[i] {
          Object(obj) => {
            let pc = match req_non_neg_int(obj, "pc") {
              Ok(v) => v
              Err(e) => return Err(e)
            }
            if pc <= prev_pc {
              return Err("instruction pc must be strictly increasing at index " + i.to_string())
            }
            prev_pc = pc
            let op = match req_string(obj, "op") {
              Ok(v) => v
              Err(e) => return Err(e)
            }
            let operands : Array[Operand] = []
            match obj.get("operands") {
              None => ()
              Some(Array(ops)) =>
                for k = 0; k < ops.length(); k = k + 1 {
                  match ops[k] {
                    Number(_, ..) =>
                      match parse_exact_i32(ops[k], "operand") {
                        Ok(v) => operands.push(Operand::IntOp(v))
                        Err(e) => return Err(e)
                      }
                    String(s) => operands.push(Operand::StrOp(s))
                    _ => return Err("instruction operand must be int32 or string")
                  }
                }
              _ => return Err("instruction 'operands' must be an array")
            }
            out.push({ pc, op, operands })
          }
          _ => return Err("instruction must be an object")
        }
      }
      Ok(out)
    }
    _ => Err("'instructions' must be an array")
  }
}

///|
fn parse_function(j : Json) -> Result[IrFunction, String] {
  match j {
    Object(obj) => {
      let function_path : Array[Int] = []
      match obj.get("function_path") {
        Some(Array(arr)) => {
          if arr.length() == 0 {
            return Err("'function_path' must not be empty")
          }
          for i = 0; i < arr.length(); i = i + 1 {
            match parse_exact_i32(arr[i], "function_path[" + i.to_string() + "]") {
              Err(e) => return Err(e)
              Ok(v) =>
                if v < 0 {
                  return Err("function_path indices must be non-negative")
                } else {
                  function_path.push(v)
                }
            }
          }
        }
        _ => return Err("missing or invalid 'function_path'")
      }
      let arg_count = match req_non_neg_int(obj, "arg_count") {
        Ok(v) => v
        Err(e) => return Err(e)
      }
      let local_count = match req_non_neg_int(obj, "local_count") {
        Ok(v) => v
        Err(e) => return Err(e)
      }
      let flags = match obj.get("flags") {
        Some(fj) =>
          match parse_flags(fj) {
            Ok(v) => v
            Err(e) => return Err(e)
          }
        None => return Err("missing 'flags'")
      }
      let constant_pool = match obj.get("constant_pool") {
        Some(cj) =>
          match parse_const_pool(cj) {
            Ok(v) => v
            Err(e) => return Err(e)
          }
        None => return Err("missing 'constant_pool'")
      }
      let instructions = match obj.get("instructions") {
        Some(ij) =>
          match parse_instructions(ij) {
            Ok(v) => v
            Err(e) => return Err(e)
          }
        None => return Err("missing 'instructions'")
      }
      Ok({
        function_path,
        arg_count,
        local_count,
        flags,
        constant_pool,
        instructions,
      })
    }
    _ => Err("function entry must be an object")
  }
}

///|
pub fn parse_ir_module(input : String) -> Result[IrModule, String] {
  let parsed = try {
    @json.parse(input)
  } catch {
    e => return Err("malformed JSON: " + e.to_string())
  }
  match parsed {
    Object(obj) => {
      let schema = match req_string(obj, "schema") {
        Ok(s) =>
          if s == "qute.ir.v1" {
            s
          } else {
            return Err("unsupported schema version: " + s)
          }
        Err(e) => return Err(e)
      }
      let engine_revision = match req_string(obj, "engine_revision") {
        Ok(v) => v
        Err(e) => return Err(e)
      }
      let opcode_table_sha256 = match req_sha256(obj, "opcode_table_sha256") {
        Ok(v) => v
        Err(e) => return Err(e)
      }
      let build_flags_sha256 = match req_sha256(obj, "build_flags_sha256") {
        Ok(v) => v
        Err(e) => return Err(e)
      }
      let target_abi = match req_string(obj, "target_abi") {
        Ok(v) => v
        Err(e) => return Err(e)
      }
      let bytecode_sha256 = match req_sha256(obj, "bytecode_sha256") {
        Ok(v) => v
        Err(e) => return Err(e)
      }
      let functions : Array[IrFunction] = []
      let seen_paths : Map[String, Bool] = Map([])
      match obj.get("functions") {
        Some(Array(arr)) =>
          for i = 0; i < arr.length(); i = i + 1 {
            match parse_function(arr[i]) {
              Err(e) => return Err("functions[" + i.to_string() + "]: " + e)
              Ok(f) => {
                let key = format_function_path(f.function_path)
                match seen_paths.get(key) {
                  Some(_) => return Err("duplicate function_path: " + key)
                  None => {
                    seen_paths.set(key, true)
                    functions.push(f)
                  }
                }
              }
            }
          }
        _ => return Err("missing or invalid 'functions' array")
      }
      Ok({
        schema,
        provenance: {
          engine_revision,
          opcode_table_sha256,
          build_flags_sha256,
          target_abi,
          bytecode_sha256,
        },
        functions,
      })
    }
    _ => Err("qute.ir.v1 root must be a JSON object")
  }
}

///|
fn json_str(s : String) -> String {
  Json::string(s).stringify()
}

///|
pub fn emit_ir_module_json(m : IrModule) -> String {
  let sb = StringBuilder()
  sb.write_string("{\n")
  sb.write_string("  \"schema\": " + json_str(m.schema) + ",\n")
  sb.write_string("  \"engine_revision\": " + json_str(m.provenance.engine_revision) + ",\n")
  sb.write_string("  \"opcode_table_sha256\": " + json_str(m.provenance.opcode_table_sha256) + ",\n")
  sb.write_string("  \"build_flags_sha256\": " + json_str(m.provenance.build_flags_sha256) + ",\n")
  sb.write_string("  \"target_abi\": " + json_str(m.provenance.target_abi) + ",\n")
  sb.write_string("  \"bytecode_sha256\": " + json_str(m.provenance.bytecode_sha256) + ",\n")
  sb.write_string("  \"functions\": [\n")
  for i = 0; i < m.functions.length(); i = i + 1 {
    let f = m.functions[i]
    sb.write_string("    {\n")
    sb.write_string("      \"function_path\": " + format_function_path(f.function_path) + ",\n")
    sb.write_string("      \"arg_count\": " + f.arg_count.to_string() + ",\n")
    sb.write_string("      \"local_count\": " + f.local_count.to_string() + ",\n")
    sb.write_string("      \"flags\": {")
    sb.write_string("\"is_strict\": " + f.flags.is_strict.to_string() + ", ")
    sb.write_string("\"is_constructor\": " + f.flags.is_constructor.to_string() + ", ")
    sb.write_string("\"is_async\": " + f.flags.is_async.to_string() + ", ")
    sb.write_string("\"is_generator\": " + f.flags.is_generator.to_string() + ", ")
    sb.write_string("\"has_arguments\": " + f.flags.has_arguments.to_string() + ", ")
    sb.write_string("\"has_eval\": " + f.flags.has_eval.to_string() + ", ")
    sb.write_string("\"uses_this\": " + f.flags.uses_this.to_string() + ", ")
    sb.write_string("\"has_captured_vars\": " + f.flags.has_captured_vars.to_string() + ", ")
    sb.write_string("\"has_tdz\": " + f.flags.has_tdz.to_string() + ", ")
    sb.write_string("\"has_rest_param\": " + f.flags.has_rest_param.to_string() + ", ")
    sb.write_string("\"has_default_param\": " + f.flags.has_default_param.to_string())
    sb.write_string("},\n")
    sb.write_string("      \"constant_pool\": [")
    for k = 0; k < f.constant_pool.length(); k = k + 1 {
      if k > 0 {
        sb.write_string(", ")
      }
      match f.constant_pool[k] {
        ConstValue::I32(v) => sb.write_string("{\"type\": \"i32\", \"value\": " + v.to_string() + "}")
        ConstValue::F64(v) => sb.write_string("{\"type\": \"f64\", \"value\": " + v.to_string() + "}")
        ConstValue::Str(s) => sb.write_string("{\"type\": \"string\", \"value\": " + json_str(s) + "}")
        ConstValue::Other(knd) => sb.write_string("{\"type\": \"other\", \"kind\": " + json_str(knd) + "}")
      }
    }
    sb.write_string("],\n")
    sb.write_string("      \"instructions\": [\n")
    for k = 0; k < f.instructions.length(); k = k + 1 {
      let ins = f.instructions[k]
      sb.write_string("        {\"pc\": " + ins.pc.to_string() + ", \"op\": " + json_str(ins.op) + ", \"operands\": [")
      for j = 0; j < ins.operands.length(); j = j + 1 {
        if j > 0 {
          sb.write_string(", ")
        }
        match ins.operands[j] {
          Operand::IntOp(v) => sb.write_string(v.to_string())
          Operand::StrOp(s) => sb.write_string(json_str(s))
        }
      }
      sb.write_string("]}")
      if k + 1 < f.instructions.length() {
        sb.write_string(",")
      }
      sb.write_string("\n")
    }
    sb.write_string("      ]\n")
    sb.write_string("    }")
    if i + 1 < m.functions.length() {
      sb.write_string(",")
    }
    sb.write_string("\n")
  }
  sb.write_string("  ]\n")
  sb.write_string("}\n")
  sb.to_string()
}
