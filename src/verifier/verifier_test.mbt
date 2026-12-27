///|
fn clean_flags() -> @ir.FunctionFlags {
  {
    is_strict: true,
    is_constructor: false,
    is_async: false,
    is_generator: false,
    has_arguments: false,
    has_eval: false,
    uses_this: false,
    has_captured_vars: false,
    has_tdz: false,
    has_rest_param: false,
    has_default_param: false,
  }
}

///|
fn make_fn(
  arg_count : Int,
  local_count : Int,
  ins : Array[@ir.Instruction],
) -> @ir.IrFunction {
  {
    function_path: [0],
    arg_count,
    local_count,
    flags: clean_flags(),
    constant_pool: [@ir.ConstValue::I32(0)],
    instructions: ins,
  }
}

///|
test "verify_function accepts mix(a, b, n) straight-line i32 kernel" {
  let f = make_fn(3, 1, [
    { pc: 0, op: "push_arg", operands: [IntOp(0)] },
    { pc: 1, op: "push_arg", operands: [IntOp(1)] },
    { pc: 2, op: "add", operands: [] },
    { pc: 3, op: "push_i32", operands: [IntOp(0)] },
    { pc: 4, op: "bit_or", operands: [] },
    { pc: 5, op: "put_local", operands: [IntOp(0)] },
    { pc: 6, op: "get_local", operands: [IntOp(0)] },
    { pc: 7, op: "push_arg", operands: [IntOp(2)] },
    { pc: 8, op: "shl", operands: [] },
    { pc: 9, op: "get_local", operands: [IntOp(0)] },
    { pc: 10, op: "push_arg", operands: [IntOp(2)] },
    { pc: 11, op: "neg", operands: [] },
    { pc: 12, op: "ushr", operands: [] },
    { pc: 13, op: "bit_or", operands: [] },
    { pc: 14, op: "return", operands: [] },
  ])
  assert_true(verify_function(f, 0) is Ok(_))
}

///|
test "verify_function fails closed on U32 return, untruncated add, neg-zero return, unknown opcode, >4 args, >64 ins" {
  // return a >>> 0 (U32)
  let u32_ret = make_fn(1, 0, [
    { pc: 0, op: "push_arg", operands: [IntOp(0)] },
    { pc: 1, op: "push_i32", operands: [IntOp(0)] },
    { pc: 2, op: "ushr", operands: [] },
    { pc: 3, op: "return", operands: [] },
  ])
  assert_eq(verify_function(u32_ret, 0), Err("return_u32_rejected"))

  // return a + b (untruncated Int53)
  let add_ret = make_fn(2, 0, [
    { pc: 0, op: "push_arg", operands: [IntOp(0)] },
    { pc: 1, op: "push_arg", operands: [IntOp(1)] },
    { pc: 2, op: "add", operands: [] },
    { pc: 3, op: "return", operands: [] },
  ])
  assert_eq(
    verify_function(add_ret, 0),
    Err("return_untruncated_int53_or_neg_zero_rejected"),
  )

  // return -a (possible -0 or +2^31)
  let neg_ret = make_fn(1, 0, [
    { pc: 0, op: "push_arg", operands: [IntOp(0)] },
    { pc: 1, op: "neg", operands: [] },
    { pc: 2, op: "return", operands: [] },
  ])
  assert_eq(
    verify_function(neg_ret, 0),
    Err("return_untruncated_int53_or_neg_zero_rejected"),
  )

  // unknown/heap/call/loop opcodes
  let call_fn = make_fn(1, 0, [
    { pc: 0, op: "call", operands: [] },
    { pc: 1, op: "return", operands: [] },
  ])
  assert_eq(verify_function(call_fn, 0), Err("unsupported_opcode:call"))

  // > 4 args
  let five_args = make_fn(5, 0, [
    { pc: 0, op: "push_arg", operands: [IntOp(0)] },
    { pc: 1, op: "return", operands: [] },
  ])
  assert_eq(verify_function(five_args, 0), Err("arg_count_out_of_range"))

  // > 64 instructions
  let too_long : Array[@ir.Instruction] = []
  for i = 0; i < 65; i = i + 1 {
    too_long.push({ pc: i, op: "push_i32", operands: [IntOp(1)] })
  }
  assert_eq(
    verify_function(make_fn(0, 0, too_long), 0),
    Err("instruction_count_out_of_range"),
  )

  // uninitialized local
  let uninit = make_fn(0, 1, [
    { pc: 0, op: "get_local", operands: [IntOp(0)] },
    { pc: 1, op: "return", operands: [] },
  ])
  assert_eq(verify_function(uninit, 0), Err("uninitialized_local"))
}
