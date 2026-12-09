---
name: lean-feature-implementation
description: "Use when implementing scoped features. Keep changes minimal."
version: 1.0.0
author: Hermes Agent
license: MIT
platforms: [linux, macos, windows]
metadata:
  hermes:
    tags: [implementation, feature, scope, minimal, verification]
---

# Lean Feature Implementation

Implement the requested behavior in the existing project with the smallest complete change. Favor working code over plans or broad scaffolding.

## When to Use

Use for implementing a narrowly scoped feature or correction in an existing project, especially when the user prioritizes a minimal deliverable.

## Workflow

1. Confirm the working directory and inspect existing files, entry points, dependencies, and relevant current behavior before editing. If the user named or corrected a target, treat that target as authoritative; do not assume the shell's current directory is the project root.
2. Translate the request into concrete input → behavior → output. For ambiguous wording that changes the artifact type or user-visible result, ask only if no safe obvious interpretation exists; if the user clarifies, follow the clarification literally and remove superseded behavior rather than adding another adjacent option.
3. Reuse the project's existing stack and structure. Add only dependencies needed for the requested behavior; avoid unrelated features, deployment setup, tests, and prose when the user explicitly asks for just core functionality.
4. Implement the narrowest complete path. Keep external side effects and generated artifacts bounded and temporary; explain unavoidable transfer/storage requirements where the behavior requires them.
5. Verify with the project's interpreter/tooling: compile/import checks and a small direct behavior probe when practical. Do not claim completion from file writes alone, and do not substitute a broad test suite when the request explicitly excludes tests.
6. Report the changed project path, the specific behavior, and the verification actually performed. Keep the summary proportional to the request.

## Pitfalls

- Resolve the user's requested output type before coding: extracting one image from a video is not the same as creating a still-image video with its audio, and a follow-up correction means replace the mistaken behavior, not preserve it as an extra option.
- Do not infer an end-of-input event where the platform provides none; use an explicit completion action and state it briefly.
- Avoid adding scaffolding or speculative features when the user asks for core functionality only; scope creep obscures whether the requested behavior works.
- Run a real focused operation for media or file transformation code: successful imports do not prove the output count, format, or retained streams match the request.
- Keep the user's chosen identifiers, option labels, and values intact unless the implementation requires a documented platform constraint.
- When media handling misses an upload, inspect the platform's message payload shape and include that payload type in both the handler filter and dispatch logic; a video sent normally and the same video sent as a document arrive in different fields and filters.
- When a user activates a persistent chat mode, dispatch every supported update type through that mode before menu/function handlers, and keep its state until explicit end or process shutdown; otherwise media handlers can escape the session and prompt for a menu.
- Distinguish platform file references from model inputs: use file IDs to fetch/resend through that platform, attach supported media bytes or extracted content to the model, and include the opaque ID in the prompt only when the user explicitly needs the model to know it.
- For subscription-backed OAuth in a bot, integrate through the provider's supported CLI/app-server auth flow and native credential store; never ask for or persist refresh tokens in chat or `.env`, and restrict auth/session actions to private chats and an explicit user allowlist because the bot shares the host's account entitlement.
- For AI-requested platform actions, retain native artifact references and mapping metadata in the bot's session state; the model cannot send Telegram documents unless the bot implements and invokes `send_document` itself, and forwarding a file ID as prompt text is not the action. Expose that capability as an explicit button/command rather than relying on the model to remember a hidden trigger; a send request can arrive before the documents, so keep the request/state available and let the user trigger the action after uploads finish.
- Keep action mapping domain-neutral: request structured results keyed to exact original filenames, validate every mapping before side effects, reuse original platform IDs where requested, and leave unmatched items queued instead of guessing.
