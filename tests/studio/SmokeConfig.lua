-- Test-only settings; real production Rules/timers are never changed.
return {
 FullCollection=true, -- Rescue each of the six species through the real prompts.
 RequiredTotalStorms=3, -- With FullCollection, this exercises the real victory condition.
 TotalTimeoutSeconds=780,
 InitialStateTimeoutSeconds=50,
}
