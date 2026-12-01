# Guard triage

Read the guard, its tests, and the owner's recorded policy. Classify the
report before changing anything. A deliberate conservative refusal may match
policy even when its message could be clearer. If policy is unclear and the
choice changes what the guard stops, keep the current rule while seeking an
owner decision.

Feed the reported operation to the classifier as data. Use disposable
fixtures. Include both an allowed case and a blocked case from the contract.
Keep coverage for executable content inside shell or remote command strings.
When a shadow command is involved, verify what executable actually resolves.

If a dependency behaves as designed, fix the consumer's bad assumption.
When a guard violates its policy, add a failing regression at the guard
boundary, fix that cause, and verify both sides of the policy.
