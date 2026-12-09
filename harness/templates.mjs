// MutuCode canvases for arm 3 (team) and arm 5 (Claude builds, GPT reviews). FROZEN with the plan:
// every task uses the same template; only the task statement and the task's publicTest change.
// Track R (PLAN decision 14) uses its own arm 3 template, `research` below, with timed phases.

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

// `reproduceBy`: track U (PLAN decision 15) gives the Reproduce node to Claude so GPT on ChatGPT Plus only debates
// and reviews; the code track used GPT.
function team(statement, publicTest, models, { reproduceBy = 'codex' } = {}) {
  const claude = member('claude', models.claude, 'Claude');
  const codex = member('codex', models.codex, 'GPT');
  const reproducer = reproduceBy === 'claude' ? claude : codex;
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
      { key: 'reproduce', title: 'Reproduce', member: reproducer, position: { x: 380, y: 340 }, prompt:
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

// ---------- track R (open-ended optimisation): arm 3 research template, PLAN decision 14 ----------
// Phase times are minutes from the start of the run; drive-mutucode.mjs enforces them (spec.phases).
const RESEARCH_TOTAL_MIN = 240;
export const RESEARCH_PHASES = {
  planCapMin: 30, // the plan should end by minute 20; at 30 it is told to conclude, at 35 it is stopped
  planStopMin: 35,
  // No mid-turn messages to explorers: MutuCode 087e4fe keeps a session id only after a completed turn, so steering
  // a node in its first turn would restart it without its context. Explorers are stopped at exploreEndMin instead.
  wrapUpMin: 145, // explorers that stop after this are not resumed
  exploreEndMin: 150, // explorers still running are stopped; Integrate starts (earlier if both explorers gave up)
  reviewAtMin: 180, // GPT reviews the integrated solution once; its findings are queued for Integrate
  reviewSteerMin: 215, // findings still queued then are steered in, if Integrate has a session to resume
  quickResumes: 3, // a node whose resumes end within a minute this many times in a row is not resumed again
  messages: {
    planConclude: 'Time is up for planning (minute 30). Conclude now: end with the <delegate to="Explore A"> and <delegate to="Explore B"> blocks.',
    exploreContinue: 'You stopped before your phase ended. About {MINUTES} minutes remain until the explore phase ends at minute 150. Keep improving your approach in your folder and test it with the local tools; at minute 150 your folder and your report go to Integrate.',
    reviewFindings: 'Findings from Review (GPT) on /work/solution.cpp at about minute {MINUTE}. Check them and act on the ones that hold up:',
  },
};

const RESEARCH_ROLES = 'Your team: Plan (a Claude + GPT debate that picks two different approaches), Explore A and Explore B (each develops one approach in its own folder), Integrate (builds the final solution from the better one and keeps improving it until the time runs out) and Review (GPT, checks the integrated solution once, around minute 180).';
const RESEARCH_TIMELINE = 'Timeline in minutes from the start of the run (240 in total): Plan 0-20, Explore A and B 20-150, Integrate 150-240, Review about 180. The harness keeps time and tells you when your phase ends.';

function research(statement, publicTest, models, { dirEnv, jobsEnv }) {
  const claude = member('claude', models.claude, 'Claude');
  const codex = member('codex', models.codex, 'GPT');
  const task = `\n\n---\n\n${statement}`;
  const scoreIn = (dir, jobs) => `${dirEnv}=${dir} ${jobsEnv}=${jobs} ${publicTest}`;
  const explore = (x, other) => {
    const dir = `/work/explore-${x.toLowerCase()}`;
    return `You are the Explore ${x} node of a MutuCode team. ${RESEARCH_ROLES}
${RESEARCH_TIMELINE}
Your work order is in the Plan's delegate block; the full task is below. If there is no work order, choose an approach yourself; Explore ${other} works on a different one.
Work only in ${dir}/ (it holds a copy of the task's starter solution if /work has one); keep your current best version in ${dir}/solution.cpp (or solution.py). Explore ${other} works in /work/explore-${other.toLowerCase()}/ at the same time: do not touch its folder or /work/solution.cpp.
Score your version with \`${scoreIn(dir, 3)}\` (the header of the scorer explains its options; choose seeds as you need). Use at most 3 parallel processes for any test or experiment: the other explorer shares the 6 CPU cores.
Keep a valid version in ${dir}/solution.cpp at all times (experiment on copies): at minute 150 your phase ends, you may be stopped in the middle of a step, and whatever is in your folder then goes to Integrate. Keep improving your approach until then. Whenever you stop, end with a short report: the approach, its mean local score and on which seeds, what worked and what did not, and ideas worth combining. Mark your best file with <artifact path="${dir}/solution.cpp" note="best version"/> (or the .py).${task}`;
  };
  return {
    nodes: [
      { key: 'plan', title: 'Plan', members: [claude, codex], council: { councilMode: 'debate', councilRounds: 2 }, position: { x: 0, y: 200 }, prompt:
`You are the Plan node of a MutuCode team: a debate between Claude and GPT. ${RESEARCH_ROLES}
${RESEARCH_TIMELINE}
1. Read the task below and look at /work (local tools, starter solution, scorer). Keep this short: the whole debate should end by minute 20.
2. Agree on two substantially different approaches (different algorithms or search strategies, not two parameter settings of one), each with its key ideas, its main risk, and how to tell early whether it works. Point to evidence (constraints, the score formula, quick measurements) and say plainly where you disagree.
3. Do not write the solution yourself. End with one <delegate to="Explore A"> block and one <delegate to="Explore B"> block, each a self-contained work order for one approach.${task}` },
      { key: 'exploreA', title: 'Explore A', member: claude, position: { x: 380, y: 60 }, verifyCommand: scoreIn('/work/explore-a', 3), prompt: explore('A', 'B') },
      { key: 'exploreB', title: 'Explore B', member: claude, position: { x: 380, y: 340 }, verifyCommand: scoreIn('/work/explore-b', 3), prompt: explore('B', 'A') },
      // Manual trigger: the cascade never starts it; the driver does, at the end of the explore phase.
      { key: 'integrate', title: 'Integrate', member: claude, manualTrigger: true, position: { x: 760, y: 200 }, verifyCommand: publicTest, prompt:
`You are the Integrate node of a MutuCode team. ${RESEARCH_ROLES}
${RESEARCH_TIMELINE}
Your parents are Explore A and Explore B: their reports and folders (/work/explore-a, /work/explore-b) are your input; the full task is below.
1. Compare the two versions on the same seeds with the local scorer (\`${scoreIn('/work/explore-a', 6)}\`, likewise for explore-b). Start from the better one and take over ideas from the other where they help.
2. The graded file is /work/solution.cpp (or /work/solution.py). Put your best version there early and keep it valid at all times; check it with \`${publicTest}\`.
3. Keep improving it until the time runs out, testing with the local tools. The 6 CPU cores are yours now; while Review runs its check (around minute 180) use at most 4 parallel processes. You will receive Review's findings: act on the ones that hold up.
Whatever is in /work/solution.cpp (or .py) when the time runs out is graded.${task}` },
      // No edges: the driver starts it at reviewAtMin and forwards its findings to Integrate.
      { key: 'review', title: 'Review', member: codex, position: { x: 1140, y: 200 }, prompt:
`You are the Review node of a MutuCode team. ${RESEARCH_ROLES}
${RESEARCH_TIMELINE}
It is about minute 180. Integrate is still improving /work/solution.cpp (the graded file); the explorers' versions are in /work/explore-a and /work/explore-b. The full task is below.
Review the current /work/solution.cpp: bugs, invalid output on unusual inputs, time-limit risk (it must stay well inside the CPU limit on every test), and the most promising improvements given the score formula. You may run the local scorer with at most 2 parallel processes on a copy in /tmp (\`${dirEnv}=/tmp/review ${jobsEnv}=2 ${publicTest}\` after copying the solution there); do not edit anything under /work.
End with a numbered list of findings, most important first, each with its evidence and a concrete suggestion. The list is sent to Integrate.${task}` },
    ],
    edges: [['plan', 'exploreA'], ['plan', 'exploreB'], ['exploreA', 'integrate'], ['exploreB', 'integrate']],
    run: ['plan', 'exploreA', 'exploreB'],
    setup: { exploreDirs: ['/work/explore-a', '/work/explore-b'] },
    phases: RESEARCH_PHASES,
  };
}

/** Canvas spec for drive-mutucode.mjs. `statement` = prompt header + task prompt. Track R (arm 3 only) uses the
 *  research template; `research` = { dirEnv, jobsEnv, continueMessage, continueMinLeft }. */
export function canvasSpec(arm, { statement, publicTest, models, limitMin, name, track, research: r }) {
  if (track === 'R') {
    if (arm !== 3) throw new Error(`track R has no template for arm ${arm}`);
    const spec = research(statement, publicTest, models, r);
    // Phase times are written for the 240-minute limit. A shorter --limit-min (only the functional trial run before
    // the formal runs, PLAN decision 14) scales them in proportion; the prompts keep the 240-minute timeline.
    const k = limitMin / RESEARCH_TOTAL_MIN;
    const scaled = Object.fromEntries(Object.entries(spec.phases).map(([key, v]) =>
      [key, typeof v === 'number' && key.endsWith('Min') ? Math.round(v * k * 10) / 10 : v]));
    return { name, limitMin, settings: MUTUCODE_SETTINGS, ...spec,
      phases: { ...scaled, continueMessage: r.continueMessage, continueMinLeft: r.continueMinLeft } };
  }
  if (track === 'U') {
    if (arm !== 3) throw new Error(`track U has no template for arm ${arm}`);
    return { name, limitMin, settings: MUTUCODE_SETTINGS, ...team(statement, publicTest, models, { reproduceBy: 'claude' }) };
  }
  const build = arm === 3 ? team : arm === 5 ? pair : null;
  if (!build) throw new Error(`arm ${arm} is not a MutuCode arm`);
  return { name, limitMin, settings: MUTUCODE_SETTINGS, ...build(statement, publicTest, models) };
}
