///|
#derive(Debug, Eq)
pub(all) enum ValType {
  I32
  U32
  PendingInt53
}

///|
#derive(Debug, Eq)
pub(all) enum VerifiedOp {
  AssignArg(Int, Int)
  AssignConst(Int, Int)
  AssignLocal(Int, Int)
  StoreLocal(Int, Int)
  BitAnd(Int, Int, Int)
  BitOr(Int, Int, Int)
  BitXor(Int, Int, Int)
  BitNot(Int, Int)
  Shl(Int, Int, Int)
  Ushr(Int, Int, Int)
  AddWrap(Int, Int, Int)
  SubWrap(Int, Int, Int)
  NegWrap(Int, Int)
  ReturnI32(Int)
}

///|
#derive(Debug, Eq)
pub(all) struct VerifiedFunction {
  function_index : Int
  function_path : Array[Int]
  arg_count : Int
  local_count : Int
  temp_count : Int
  ops : Array[VerifiedOp]
}

///|
#derive(Debug, Eq)
pub(all) struct SelectionEntry {
  function_path : Array[Int]
  eligible : Bool
  generated_symbol : String?
  reason : String
  instruction_count : Int
  arg_count : Int
}

///|
#derive(Debug, Eq)
pub(all) struct VerifyModuleResult {
  verified : Array[VerifiedFunction]
  selections : Array[SelectionEntry]
}

///|
fn check_flags(flags : @ir.FunctionFlags) -> String? {
  if flags.is_constructor {
    return Some("unsupported_flag:is_constructor")
  }
  if flags.is_async {
    return Some("unsupported_flag:is_async")
  }
  if flags.is_generator {
    return Some("unsupported_flag:is_generator")
  }
  if flags.has_arguments {
    return Some("unsupported_flag:has_arguments")
  }
  if flags.has_eval {
    return Some("unsupported_flag:has_eval")
  }
  if flags.uses_this {
    return Some("unsupported_flag:uses_this")
  }
  if flags.has_captured_vars {
    return Some("unsupported_flag:has_captured_vars")
  }
  if flags.has_tdz {
    return Some("unsupported_flag:has_tdz")
  }
  if flags.has_rest_param {
    return Some("unsupported_flag:has_rest_param")
  }
  if flags.has_default_param {
    return Some("unsupported_flag:has_default_param")
  }
  None
}

///|
fn req_single_int_operand(ins : @ir.Instruction) -> Result[Int, String] {
  if ins.operands.length() != 1 {
    return Err("invalid_operand_count:" + ins.op)
  }
  match ins.operands[0] {
    @ir.Operand::IntOp(v) => Ok(v)
    @ir.Operand::StrOp(_) => Err("invalid_operand_type:" + ins.op)
  }
}

///|
fn req_no_operands(ins : @ir.Instruction) -> Result[Unit, String] {
  if ins.operands.length() != 0 {
    Err("invalid_operand_count:" + ins.op)
  } else {
    Ok(())
  }
}

///|
pub fn verify_function(
  fn_ir : @ir.IrFunction,
  fn_index : Int,
) -> Result[VerifiedFunction, String] {
  if fn_ir.arg_count < 0 || fn_ir.arg_count > 4 {
    return Err("arg_count_out_of_range")
  }
  let n_ins = fn_ir.instructions.length()
  if n_ins == 0 || n_ins > 64 {
    return Err("instruction_count_out_of_range")
  }
  match check_flags(fn_ir.flags) {
    Some(reason) => return Err(reason)
    None => ()
  }
  let local_init : Array[Bool] = Array::make(fn_ir.local_count, false)
  let stack : Array[(Int, ValType)] = []
  let ops : Array[VerifiedOp] = []
  let mut next_temp = 0
  let mut returned = false

  for i = 0; i < n_ins; i = i + 1 {
    if returned {
      return Err("dead_code_after_return")
    }
    let ins = fn_ir.instructions[i]
    match ins.op {
      "push_arg" => {
        let idx = match req_single_int_operand(ins) {
          Ok(v) => v
          Err(e) => return Err(e)
        }
        if idx < 0 || idx >= fn_ir.arg_count {
          return Err("arg_index_out_of_bounds")
        }
        let dst = next_temp
        next_temp = next_temp + 1
        ops.push(VerifiedOp::AssignArg(dst, idx))
        stack.push((dst, ValType::I32))
      }
      "push_i32" => {
        let val = match req_single_int_operand(ins) {
          Ok(v) => v
          Err(e) => return Err(e)
        }
        let dst = next_temp
        next_temp = next_temp + 1
        ops.push(VerifiedOp::AssignConst(dst, val))
        stack.push((dst, ValType::I32))
      }
      "push_const" => {
        let idx = match req_single_int_operand(ins) {
          Ok(v) => v
          Err(e) => return Err(e)
        }
        if idx < 0 || idx >= fn_ir.constant_pool.length() {
          return Err("const_index_out_of_bounds")
        }
        match fn_ir.constant_pool[idx] {
          @ir.ConstValue::I32(val) => {
            let dst = next_temp
            next_temp = next_temp + 1
            ops.push(VerifiedOp::AssignConst(dst, val))
            stack.push((dst, ValType::I32))
          }
          _ => return Err("non_i32_constant")
        }
      }
      "get_local" => {
        let idx = match req_single_int_operand(ins) {
          Ok(v) => v
          Err(e) => return Err(e)
        }
        if idx < 0 || idx >= fn_ir.local_count {
          return Err("local_index_out_of_bounds")
        }
        if !local_init[idx] {
          return Err("uninitialized_local")
        }
        let dst = next_temp
        next_temp = next_temp + 1
        ops.push(VerifiedOp::AssignLocal(dst, idx))
        stack.push((dst, ValType::I32))
      }
      "put_local" => {
        let idx = match req_single_int_operand(ins) {
          Ok(v) => v
          Err(e) => return Err(e)
        }
        if idx < 0 || idx >= fn_ir.local_count {
          return Err("local_index_out_of_bounds")
        }
        match stack.pop() {
          None => return Err("stack_underflow")
          Some((src, ValType::I32)) => {
            ops.push(VerifiedOp::StoreLocal(idx, src))
            local_init[idx] = true
          }
          Some((_, ValType::U32)) => return Err("u32_local_store_rejected")
          Some((_, ValType::PendingInt53)) =>
            return Err("untruncated_local_store_rejected")
        }
      }
      "bit_and" | "bit_or" | "bit_xor" | "shl" | "ushr" => {
        match req_no_operands(ins) {
          Ok(_) => ()
          Err(e) => return Err(e)
        }
        let rhs = match stack.pop() {
          Some(v) => v
          None => return Err("stack_underflow")
        }
        let lhs = match stack.pop() {
          Some(v) => v
          None => return Err("stack_underflow")
        }
        let dst = next_temp
        next_temp = next_temp + 1
        match ins.op {
          "bit_and" => {
            ops.push(VerifiedOp::BitAnd(dst, lhs.0, rhs.0))
            stack.push((dst, ValType::I32))
          }
          "bit_or" => {
            ops.push(VerifiedOp::BitOr(dst, lhs.0, rhs.0))
            stack.push((dst, ValType::I32))
          }
          "bit_xor" => {
            ops.push(VerifiedOp::BitXor(dst, lhs.0, rhs.0))
            stack.push((dst, ValType::I32))
          }
          "shl" => {
            ops.push(VerifiedOp::Shl(dst, lhs.0, rhs.0))
            stack.push((dst, ValType::I32))
          }
          _ => {
            ops.push(VerifiedOp::Ushr(dst, lhs.0, rhs.0))
            stack.push((dst, ValType::U32))
          }
        }
      }
      "bit_not" => {
        match req_no_operands(ins) {
          Ok(_) => ()
          Err(e) => return Err(e)
        }
        let v = match stack.pop() {
          Some(x) => x
          None => return Err("stack_underflow")
        }
        let dst = next_temp
        next_temp = next_temp + 1
        ops.push(VerifiedOp::BitNot(dst, v.0))
        stack.push((dst, ValType::I32))
      }
      "add" | "sub" => {
        match req_no_operands(ins) {
          Ok(_) => ()
          Err(e) => return Err(e)
        }
        let rhs = match stack.pop() {
          Some(v) => v
          None => return Err("stack_underflow")
        }
        let lhs = match stack.pop() {
          Some(v) => v
          None => return Err("stack_underflow")
        }
        if lhs.1 != ValType::I32 || rhs.1 != ValType::I32 {
          return Err("add_sub_requires_i32_operands")
        }
        let dst = next_temp
        next_temp = next_temp + 1
        if ins.op == "add" {
          ops.push(VerifiedOp::AddWrap(dst, lhs.0, rhs.0))
        } else {
          ops.push(VerifiedOp::SubWrap(dst, lhs.0, rhs.0))
        }
        stack.push((dst, ValType::PendingInt53))
      }
      "neg" => {
        match req_no_operands(ins) {
          Ok(_) => ()
          Err(e) => return Err(e)
        }
        let v = match stack.pop() {
          Some(x) => x
          None => return Err("stack_underflow")
        }
        if v.1 != ValType::I32 {
          return Err("neg_requires_i32_operand")
        }
        let dst = next_temp
        next_temp = next_temp + 1
        ops.push(VerifiedOp::NegWrap(dst, v.0))
        stack.push((dst, ValType::PendingInt53))
      }
      "to_int32" => {
        match req_no_operands(ins) {
          Ok(_) => ()
          Err(e) => return Err(e)
        }
        let v = match stack.pop() {
          Some(x) => x
          None => return Err("stack_underflow")
        }
        stack.push((v.0, ValType::I32))
      }
      "return" => {
        match req_no_operands(ins) {
          Ok(_) => ()
          Err(e) => return Err(e)
        }
        if i + 1 != n_ins {
          return Err("dead_code_after_return")
        }
        if stack.length() != 1 {
          return Err("non_unit_stack_at_return")
        }
        match stack.pop() {
          Some((src, ValType::I32)) => {
            ops.push(VerifiedOp::ReturnI32(src))
            returned = true
          }
          Some((_, ValType::U32)) => return Err("return_u32_rejected")
          Some((_, ValType::PendingInt53)) =>
            return Err("return_untruncated_int53_or_neg_zero_rejected")
          None => return Err("stack_underflow")
        }
      }
      other => return Err("unsupported_opcode:" + other)
    }
  }
  if !returned {
    return Err("missing_return")
  }
  Ok({
    function_index: fn_index,
    function_path: fn_ir.function_path,
    arg_count: fn_ir.arg_count,
    local_count: fn_ir.local_count,
    temp_count: next_temp,
    ops,
  })
}

///|
pub fn verify_module(m : @ir.IrModule) -> VerifyModuleResult {
  let verified : Array[VerifiedFunction] = []
  let selections : Array[SelectionEntry] = []
  let mut next_id = 0
  for i = 0; i < m.functions.length(); i = i + 1 {
    let f = m.functions[i]
    match verify_function(f, next_id) {
      Ok(vf) => {
        let sym = "qute_fn_" + next_id.to_string()
        next_id = next_id + 1
        verified.push(vf)
        selections.push({
          function_path: f.function_path,
          eligible: true,
          generated_symbol: Some(sym),
          reason: "eligible",
          instruction_count: f.instructions.length(),
          arg_count: f.arg_count,
        })
      }
      Err(reason) =>
        selections.push({
          function_path: f.function_path,
          eligible: false,
          generated_symbol: None,
          reason,
          instruction_count: f.instructions.length(),
          arg_count: f.arg_count,
        })
    }
  }
  { verified, selections }
}
