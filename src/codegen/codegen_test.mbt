///|
test "emit_c11 generates deterministic UB-free C11 with sequential symbols and no identifier injection" {
  let ir_json =
    #|{
    #|  "schema": "qute.ir.v1",
    #|  "engine_revision": "evil() { system(\"id\"); } //",
    #|  "opcode_table_sha256": "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa",
    #|  "build_flags_sha256": "bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb",
    #|  "target_abi": "x86_64-unknown-linux-gnu",
    #|  "bytecode_sha256": "cccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccc",
    #|  "functions": [
    #|    {
    #|      "function_path": [0, 2],
    #|      "arg_count": 3,
    #|      "local_count": 1,
    #|      "flags": {
    #|        "is_strict": true, "is_constructor": false, "is_async": false,
    #|        "is_generator": false, "has_arguments": false, "has_eval": false,
    #|        "uses_this": false, "has_captured_vars": false, "has_tdz": false,
    #|        "has_rest_param": false, "has_default_param": false
    #|      },
    #|      "constant_pool": [{"type": "i32", "value": -2147483648}],
    #|      "instructions": [
    #|        {"pc": 0, "op": "push_arg", "operands": [0]},
    #|        {"pc": 1, "op": "push_arg", "operands": [1]},
    #|        {"pc": 2, "op": "add", "operands": []},
    #|        {"pc": 3, "op": "push_i32", "operands": [0]},
    #|        {"pc": 4, "op": "bit_or", "operands": []},
    #|        {"pc": 5, "op": "put_local", "operands": [0]},
    #|        {"pc": 6, "op": "get_local", "operands": [0]},
    #|        {"pc": 7, "op": "push_arg", "operands": [2]},
    #|        {"pc": 8, "op": "shl", "operands": []},
    #|        {"pc": 9, "op": "get_local", "operands": [0]},
    #|        {"pc": 10, "op": "push_arg", "operands": [2]},
    #|        {"pc": 11, "op": "neg", "operands": []},
    #|        {"pc": 12, "op": "ushr", "operands": []},
    #|        {"pc": 13, "op": "bit_or", "operands": []},
    #|        {"pc": 14, "op": "return", "operands": []}
    #|      ]
    #|    }
    #|  ]
    #|}
  let m = match @ir.parse_ir_module(ir_json) {
    Ok(v) => v
    Err(e) => fail(e)
  }
  let res = @verifier.verify_module(m)
  assert_eq(res.verified.length(), 1)
  let c1 = emit_c11(m, res.verified)
  let c2 = emit_c11(m, res.verified)
  assert_eq(c1, c2)
  assert_true(c1.contains("int32_t qute_fn_0(int32_t a0, int32_t a1, int32_t a2)"))
  assert_false(c1.contains("system("))
  assert_false(c1.contains("evil("))
}
