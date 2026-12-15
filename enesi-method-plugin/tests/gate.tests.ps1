$script:GP = @('enesi-method:'); $script:GE = @('enesi-method:check')
function Gate($json) { Get-GateTarget $json $script:GP $script:GE }

Test-Case 'gate: method skill' {
    $r = Gate '{"hook_event_name":"PreToolUse","tool_name":"Skill","tool_input":{"skill":"enesi-method:tdd"}}'
    Assert-True $r.IsMethod 'IsMethod'; Assert-Equal 'enesi-method:tdd' $r.Name 'Name'; Assert-Equal '' $r.Warning 'Warning'
}
Test-Case 'gate: other plugin skill' {
    $r = Gate '{"hook_event_name":"PreToolUse","tool_name":"Skill","tool_input":{"skill":"superpowers:brainstorming"}}'
    Assert-True (-not $r.IsMethod) 'IsMethod'
}
Test-Case 'gate: exempt command' {
    $r = Gate '{"hook_event_name":"UserPromptExpansion","expansion_type":"slash_command","command_name":"enesi-method:check","prompt":"/enesi-method:check"}'
    Assert-True (-not $r.IsMethod) 'IsMethod'; Assert-Equal '' $r.Warning 'Warning'
}
Test-Case 'gate: method command' {
    $r = Gate '{"hook_event_name":"UserPromptExpansion","command_name":"enesi-method:tdd"}'
    Assert-True $r.IsMethod 'IsMethod'; Assert-Equal 'enesi-method:tdd' $r.Name 'Name'
}
Test-Case 'gate: method subagent' {
    $r = Gate '{"hook_event_name":"PreToolUse","tool_name":"Agent","tool_input":{"subagent_type":"enesi-method:reviewer","prompt":"x"}}'
    Assert-True $r.IsMethod 'IsMethod'; Assert-Equal 'enesi-method:reviewer' $r.Name 'Name'
}
Test-Case 'gate: unknown event or missing field' {
    Assert-True (-not (Gate '{"hook_event_name":"Stop"}').IsMethod) 'unknown'
    $r = Gate '{"hook_event_name":"PreToolUse","tool_name":"Skill","tool_input":{}}'
    Assert-True (-not $r.IsMethod) 'missing'; Assert-Equal '' $r.Warning 'Warning'
}
Test-Case 'gate: empty input warns' {
    $r = Gate ''; Assert-True (-not $r.IsMethod) 'IsMethod'; Assert-True ($r.Warning.Length -gt 0) 'Warning'
}
Test-Case 'gate: invalid json warns' {
    $r = Gate 'non json'; Assert-True (-not $r.IsMethod) 'IsMethod'; Assert-True ($r.Warning.Length -gt 0) 'Warning'
}
