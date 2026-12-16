package pipeline

# Run from ai-code-canary/:
#   opa test policy/ fixtures:harness/pipelines/ai-generated-canary-pipeline.yaml -v
base := data.fixtures

steps_path := "/pipeline/stages/0/stage/spec/execution/steps"

step_index(id) = i {
	base.pipeline.stages[0].stage.spec.execution.steps[i].step.identifier == id
}

remove_step(id) = json.patch(base, [{"op": "remove", "path": sprintf("%s/%d", [steps_path, step_index(id)])}])

test_sample_pipeline_allowed {
	count(deny) == 0 with input as base
}

test_non_prod_stage_missing_verify_allowed {
	p := json.patch(remove_step("verify_expanded_canary"), [{"op": "replace", "path": "/pipeline/stages/0/stage/spec/environment/environmentRef", "value": "staging"}])
	count(deny) == 0 with input as p
}

test_missing_traffic_guard_denied {
	count(deny) > 0 with input as remove_step("canary_traffic_guard_ai")
}

test_first_canary_unverified_denied {
	count(deny) > 0 with input as remove_step("verify_standard_canary")
}

test_mismatched_verify_condition_denied {
	p := json.patch(base, [{"op": "replace", "path": sprintf("%s/%d/step/when/condition", [steps_path, step_index("verify_ai_canary_longer")]), "value": "<+pipeline.variables.ai_generated> == \"false\""}])
	count(deny) > 0 with input as p
}

test_guard_after_verify_denied {
	g := step_index("canary_traffic_guard_ai")
	v := step_index("verify_ai_canary_longer")
	p := json.patch(base, [{"op": "move", "from": sprintf("%s/%d", [steps_path, g]), "path": sprintf("%s/%d", [steps_path, v])}])
	count(deny) > 0 with input as p
}

test_canary_in_step_group_denied {
	i := step_index("expand_canary_50")
	canary := base.pipeline.stages[0].stage.spec.execution.steps[i]
	p := json.patch(base, [{"op": "replace", "path": sprintf("%s/%d", [steps_path, i]), "value": {"stepGroup": {"name": "g", "identifier": "grp", "steps": [canary]}}}])
	count(deny) > 0 with input as p
}
