---
name: make-to-do
description: Convert implementation plans or conversation context into an executable, ordered task list. Use this skill whenever a user asks you to "create a todo list", "break down the plan", "make actionable tasks", or when you're about to start executing a plan and want to create structured tasks. Also use proactively when you detect the user is about to begin implementation work based on a plan. The skill extracts tasks from recent conversation or a plan file (if one exists and aligns), groups them at feature/component level, establishes dependencies, and creates them as actual tasks in the task system that you can follow through.
---

# Make To-Do: Plan to Task List

Convert a plan (from conversation context, a plan file, or both) into structured tasks using TaskCreate + TaskUpdate.

## Triggering

- **Manual**: User says "create a todo list", "break this down", "make tasks", or invokes `/make-to-do`.
- **Auto-trigger**: When the user signals start of implementation ("let's build", "start coding", "implement this") AND a clear plan exists in context. If the plan is vague, ask before creating tasks.

## Sourcing the Plan

1. Primary source: recent conversation (architecture decisions, features, steps, ordering).
2. Fallback: glob for `PLAN.md`, `plan.md`, or `implementation-plan.md` in project root only if conversation lacks a plan.
3. If both exist and conflict, ask the user which is current. Prefer the more recent/structured one.

## Pre-Flight

- **Load deferred tool schemas first.** TaskCreate, TaskUpdate, and TaskList are deferred — schemas are not loaded by default. Before any call, run `ToolSearch` with query `select:TaskCreate,TaskUpdate,TaskList`. Skipping this causes `InputValidationError` regardless of arguments.
- **Check for existing tasks.** Call `TaskList` first. If tasks for this plan already exist, update or extend them rather than creating duplicates.

## Task Extraction

Aim for 5-10 tasks at feature/component granularity. Cap at 12 without asking. If the plan has only 1-2 steps, skip the skill and just do the work.

For each task, determine:
- Acceptance criteria (what "done" looks like)
- Key technical details (files, components, patterns)
- Prerequisites (what blocks it)

## Creating Tasks

**Step 1 — Create.** Call TaskCreate for each task. Accepted params only: `subject`, `description`, `activeForm`, `metadata`. There is no `addBlockedBy` / `blockedBy` param on TaskCreate — passing one fails with "unexpected parameter".

- **subject**: Imperative form ("Set up database schema")
- **description**: Acceptance criteria, technical details, relevant context from plan
- **activeForm**: Present continuous shown in the spinner ("Setting up database schema"). Omit only if subject reads well as-is.
- **metadata**: Optional; use for tags like `{phase: "backend"}` if helpful.

**Step 2 — Wire dependencies.** After all tasks exist, make a single TaskUpdate pass using the returned IDs to set `blocks` / `blockedBy`. Do this in one batch, not interleaved with creation.

## After Creation

Output a brief summary: task count, execution order, any parallel opportunities. Then mark the first task `in_progress` and begin work — do not wait for confirmation unless the user explicitly asked to review the list first.

## Edge Cases

- **Vague plan**: Ask for clarification before creating tasks.
- **Circular dependencies**: Stop and report — the plan has an ordering issue.
- **Outdated plan file**: If conversation shows changes since the file, ask which is current.
- **Existing tasks present**: Reconcile with TaskUpdate; don't duplicate.
