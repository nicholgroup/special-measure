# AGENTS.md

The governing agent instructions for this project are in **CLAUDE.md** in this
same directory. Read it first; it applies to every agent, not only Claude Code.

Lab-wide working agreements live in the agent-neutral canonical file
`Box/Nichol Group/NG_llm_agent/AGENTS.md` and are mirrored into the global
`~/.codex/AGENTS.md` and `~/.claude/CLAUDE.md`. Project instructions may add
narrower requirements; they never relax the lab-wide ones.

## Project notes for every agent

Added 2026-12-02. CLAUDE.md stays the governing file; these notes point to project resources.

- Vendor documents for the AlazarTech ATS9440 digitizer (ATS-SDK User Guide, user manual, datasheet) are in `docs/references/`. Its `README.md` lists sources, versions, checksums and the facts used, with page numbers. Cite those files rather than recalling vendor behavior from memory.
- Task records live in `docs/agent_runs/<YYYY-MM-DD-task-slug>/` (plan, context, tasks, results, verification, final summary). `docs/` is git-ignored, so these records and the vendor PDFs exist only on this machine.
- ATS9440 NPT timeouts (`src/drivers/smcATS9440_NPT.m`): the driver reads `smdata.inst(i).data.trigTimeout` [s] when it configures the card (operation 5) and `data.shotPeriod` [s] when it arms (operation 4). Set them with `smasetNptTimeouts` before `fConfSeq2_NPT`, and clear them with `smaclearNptTimeouts` in the cleanup. `shotPeriod` is one shot, from one readout trigger to the next, and is not multiplied by `nloop`. Do not set or suggest a trigger timeout only slightly above the shot: the first wait also includes the delay from arming to the first trigger. User-facing description: the "ATS9440 NPT Acquisition Timeouts" section of `README.md`. Evidence and review: `docs/agent_runs/2026-12-02-ats9440-npt-timeouts/`.
- `tests/tSmNptTimeouts.m` saves and restores the global `smdata` instead of wiping it, so it can run in a MATLAB session that holds a live rack.
