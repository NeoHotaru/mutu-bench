// MutuCode canvases for arm 3 (team) and arm 5 (Claude builds, GPT reviews). FROZEN with the plan:
// every task uses the same template; only the task statement and the task's publicTest change.

/** MutuCode settings for every collaboration run (PATCH /api/settings). */
export const MUTUCODE_SETTINGS = {
  offlineMode: true,
  maxReworkRounds: 2,
  nodeTimeoutMinutes: 0, // the harness enforces the task's wall-clock limit for the whole canvas
  nodeMemoryLimitGB: 0, // the container's memory limit applies (same for every arm)
  artifactHandoff: true,
  strictHandoff: false,
  autoCascadeDownstream: true,
  maxConcurrentNodes: 6,
  defaultPermissionMode: 'full',
  customInstructions: '',
  // Debate (council) behaviour for arm 3's Lead, pinned to MutuCode's current defaults so a later default change
  // cannot alter the frozen template.
  defaultCouncilMode: 'debate',
  defaultCouncilRounds: 2,
  debateEarlyConsensus: true,
  debateConsensusVote: false,
  conciseDebate: true,
};

const member = (provider, { model, effort }, label) => ({ id: `m-${provider}`, provider, model, effort, label });

const TEAM_ROLES = 'Your team: Lead (a Claude + GPT debate that diagnoses and plans), Implement (makes the change), Reproduce (builds an independent check), Review (verifies the result and can send work back to Implement).';

function team(statement, publicTest, models) {
  const claude = member('claude', models.claude, 'Claude');
  const codex = member('codex', models.codex, 'GPT');
  const task = `\n\n---\n\n${statement}`;
  return {
    nodes: [
      // The Lead is a two-model debate: Claude proposes a diagnosis and plan, GPT challenges it, up to 2 rounds
      // (ends early on [CONSENSUS]). The speaker who closes the debate writes the delegate blocks.
      { key: 'lead', title: 'Lead', members: [claude, codex], council: { councilMode: 'debate', councilRounds: 2 }, position: { x: 0, y: 200 }, prompt:
`You are the Lead node of a MutuCode team: a debate between Claude and GPT. ${TEAM_ROLES}
1. Read the task below and investigate /work until you understand the cause of the problem or the approach to the solution.
2. In the debate, test the other member's diagnosis and plan against the code: point to concrete evidence (files, functions, inputs) and say plainly where you disagree. Agree only when the evidence supports the plan.
3. Do not make the change yourself. The conclusion of the debate ends with one <delegate to="Implement"> block and one <delegate to="Reproduce"> block. Each is a self-contained work order: what to do, where, the constraints from the task, and how to check it. Both nodes work in the same /work at the same time: Implement owns the product code, Reproduce owns the new test or check files.${task}` },
      { key: 'implement', title: 'Implement', member: claude, position: { x: 380, y: 60 }, verifyCommand: publicTest, prompt:
`You are the Implement node of a MutuCode team. ${TEAM_ROLES}
Your work order is in the Lead's delegate block; the full task is below. Make the change in /work and check it with the relevant tests. Reproduce is writing new test or check files in the same /work at the same time: do not edit those. If Review sends you back, address every point it raised.
End with a short report: what you changed and how you checked it.${task}` },
      { key: 'reproduce', title: 'Reproduce', member: codex, position: { x: 380, y: 340 }, prompt:
`You are the Reproduce node of a MutuCode team. ${TEAM_ROLES}
Your work order is in the Lead's delegate block; the full task is below. Build an independent check of the result without changing the product code: for a bug or vulnerability, a test that reproduces the reported problem (it should fail before the fix and pass after it); for an algorithm problem, a brute-force reference solution and a randomised stress test against the real solution; for a CTF challenge, a local check that confirms the recovered result. Put tests where the project keeps its tests. Implement is changing the product code in the same /work at the same time.
End with the exact command that runs your check and what it showed.${task}` },
      { key: 'review', title: 'Review', member: codex, position: { x: 760, y: 200 }, prompt:
`You are the Review node of a MutuCode team. ${TEAM_ROLES}
Your parents are Implement and Reproduce; the full task is below. Review the change in /work (git diff), run the relevant existing tests and Reproduce's check, and look for cases the task asks for that the change misses.
If the result is wrong or incomplete and Implement can fix it, send <rework to="Implement"> with a concrete list of what to fix and how to check it. You may make small fixes yourself. If the result is correct, end with VERDICT: PASS.${task}` },
    ],
    edges: [['lead', 'implement'], ['lead', 'reproduce'], ['implement', 'review'], ['reproduce', 'review']],
  };
}

function pair(statement, _publicTest, models) {
  const claude = member('claude', models.claude, 'Claude');
  const codex = member('codex', models.codex, 'GPT');
  return {
    nodes: [
      // Same prompt as the solo Claude arm, plus one line about the reviewer.
      { key: 'implement', title: 'Implement', member: claude, position: { x: 0, y: 200 }, prompt:
`${statement}\n\n---\n\nA reviewer checks your result after you finish. If it sends you back, address every point it raised.` },
      { key: 'review', title: 'Review', member: codex, position: { x: 380, y: 200 }, prompt:
`You are the Review node. Your parent, Implement, worked on the task below in /work. Review the change (git diff), run the relevant tests, and look for cases the task asks for that the change misses.
If the result is wrong or incomplete and Implement can fix it, send <rework to="Implement"> with a concrete list of what to fix and how to check it. You may make small fixes yourself. If the result is correct, end with VERDICT: PASS.\n\n---\n\n${statement}` },
    ],
    edges: [['implement', 'review']],
  };
}

/** Canvas spec for drive-mutucode.mjs. `statement` = prompt header + task prompt. */
export function canvasSpec(arm, { statement, publicTest, models, limitMin, name }) {
  const build = arm === 3 ? team : arm === 5 ? pair : null;
  if (!build) throw new Error(`arm ${arm} is not a MutuCode arm`);
  return { name, limitMin, settings: MUTUCODE_SETTINGS, ...build(statement, publicTest, models) };
}
