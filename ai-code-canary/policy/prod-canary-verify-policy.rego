# Rego v0. Attach to a Pipeline policy set On Run (and On Save) with "Error and exit".
# Every K8sCanaryDeploy in a production stage must be followed, before the next canary, by
# a canary_traffic_guard_* ShellScript step and then a Verify step whose conditions match.
# Canaries inside stepGroups or parallel blocks are denied; extend the policy before using those shapes.
package pipeline

prod_environment_ref = "REPLACE_ME_PROD_ENVIRONMENT_REF"

guard_prefix = "canary_traffic_guard"

prod_stage[stage] {
	stage := input.pipeline.stages[_].stage
	stage.type == "Deployment"
	stage.spec.environment.environmentRef == prod_environment_ref
}

deny[msg] {
	stage := prod_stage[_]
	steps := stage.spec.execution.steps
	steps[i].step.type == "K8sCanaryDeploy"
	not gated(steps, i)
	msg := sprintf("Production stage '%s': canary step '%s' needs a traffic guard and a Verify step before the next canary", [stage.name, steps[i].step.identifier])
}

deny[msg] {
	stage := prod_stage[_]
	group := stage.spec.execution.steps[_].stepGroup
	group.steps[_].step.type == "K8sCanaryDeploy"
	msg := sprintf("Production stage '%s': canaries inside step group '%s' are not supported by this policy", [stage.name, group.identifier])
}

deny[msg] {
	stage := prod_stage[_]
	stage.spec.execution.steps[_].parallel[_].step.type == "K8sCanaryDeploy"
	msg := sprintf("Production stage '%s': parallel canaries are not supported by this policy", [stage.name])
}

gated(steps, i) {
	some j, k
	steps[j].step.type == "ShellScript"
	startswith(steps[j].step.identifier, guard_prefix)
	steps[k].step.type == "Verify"
	i < j
	j < k
	k < next_canary(steps, i)
	condition_ok(steps[i], steps[j])
	condition_ok(steps[i], steps[k])
}

later_canaries(steps, i) = {j | steps[j].step.type == "K8sCanaryDeploy"; j > i}

next_canary(steps, i) = n {
	count(later_canaries(steps, i)) > 0
	n := min(later_canaries(steps, i))
} else = n {
	n := count(steps)
}

condition(s) = c {
	c := s.step.when.condition
} else = "" {
	true
}

condition_ok(canary, gate) {
	condition(gate) == ""
}

condition_ok(canary, gate) {
	condition(gate) == condition(canary)
}
