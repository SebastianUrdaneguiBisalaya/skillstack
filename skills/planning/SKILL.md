---
name: planning
description: Turn a product idea into a researched plan (questionnaire, similar products with features and pricing, added value, a build verdict, a small first version and a list of issues), saved in planning/. Use when the user brings a product or feature idea to evaluate or plan.
---

# Planning

Turn an idea into a plan that starts small: the minimal product that already adds value, then the next stages. Never propose building something huge up front.

## Workflow

1. **Capture the idea.** Create `planning/<YYYY-MM-DD>-<slug>/` at the project root (add `-2`, `-3` if it exists) and write `idea.md` from `templates/idea.md`, using only what the user said, well written.
2. **Questionnaire.** Ask only the questions whose answer is missing and would change the plan: problem, target users, how they solve it today, platform, revenue model, constraints (time, budget, team).
   - Up to 5 questions: ask them in the chat, numbered, in one message.
   - More than 5: write `questionnaire.md` from `templates/questionnaire.md` and ask the user to fill it in.
   - Record the answers in the "Answers" section of `idea.md`. Do not research before the answers arrive.
3. **Research.** Find at most **5 similar products** in at most **2 search rounds**. For each: audience, pricing and key features, every data point with its source URL and the date checked. Write `research.md` from `templates/research.md`. If the agent has no web search, say so, write that in `research.md`, and do not invent anything. Follow `references/research.md`.
4. **Analyze.** Write `plan.md` from `templates/plan.md`: added value versus the similar products, product-market fit hypotheses with cheap ways to validate them, the verdict (**build**, **do not build** or **change the approach**) with reasons, and risks and considerations. Follow `references/analysis.md`.
5. **Scope.** Define the minimal product: the smallest set of features that already delivers the added value. Then the next stages and what is out of scope. There is no maximum number of issues, but every issue belongs to a stage, and the minimal product comes first (see "Minimal product" in `references/analysis.md`).
6. **Clean up.** Delete every page or file downloaded during the task. Only the markdown documents stay in the plan folder.
7. **Validate.** `scripts/validate-plan.sh planning/<folder>` must pass. Fix every error it prints; never edit it to make a check pass.
8. **Answer** in the chat with the summary (format below) and wait.
9. **Issues.** Only when the user confirms, and only if the project repository exists: create the minimal product issues with the `github` skill, then write their numbers in the Issues table of `plan.md`. Without a repository, the issues stay listed in `plan.md`.

## Model (Claude only)

Work on the idea in a subagent with `model: sonnet`. Do not change the session model.

- The subagent does the writing and research of steps 1 and 3 to 7. The main agent talks to the user: the questionnaire (step 2), the answer (step 8) and the confirmation (step 9).
- The subagent does not see the conversation: pass it this skill, the user's idea in their words, the answers and the plan folder.
- It follows every rule of this skill.

Agents other than Claude, or without subagents, do these steps themselves.

## Scripts

Run them from the project root, by the skill's relative path (for example `.claude/skills/planning/scripts/validate-plan.sh planning/<folder>`), each as its own command.

## Hard rules

- Use only what the user said and what the research found with a source. NEVER invent requirements, competitors, features or prices.
- Every competitor data point has a source URL and the date checked. A price that is not public is written as "Not published".
- At most 5 similar products and 2 search rounds.
- The first stage is always the minimal product. Do not recommend building everything at once.
- Product-market fit is written as hypotheses to validate, never as a certainty.
- All documents are written in English.
- Plan folders are versioned in git. Do not rewrite a past plan: a new iteration gets a new folder. Only the Issue column of the Issues table may be filled in later.
- Delete all downloaded data when the task ends.
- Do not create issues without the user's confirmation, and only in the project's own repository.
- The chat answer is short. Details go in the documents.

## Summary format

```
Plan: <idea>
Verdict: <build | do not build | change the approach> - <one-line reason>
Added value: <one line>
Minimal product: <n> issues. Next stages: <n>.
Files: planning/<folder>/
Create the minimal product issues?
```

Without a repository, replace the last line with `No repository yet: the issues are listed in plan.md.` With a "do not build" verdict, omit it.
