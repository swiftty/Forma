#!/usr/bin/env python3
"""PR comment operation panel: post, detect, reset and report on it.

The bot posts one panel comment on a pull request:

    <!-- forma-actions-panel -->
    ## Actions

    - [ ] Run benchmark on macOS

    ## Status

    - Benchmark: Idle

A maintainer ticks a checkbox by editing the comment (``issue_comment``
``edited`` events). ``pr-comment.yml`` verifies that the edit happened on
a pull request, on this bot's panel comment, and by a user whose
repository permission is ``admin`` or ``maintain`` (checked with the
collaborators API), then dispatches the matching workflow and resets
the box. ``benchmark.yml`` reports ``Success`` / ``Failure`` back here.

Subcommands:

    post-panel --comments-file PATH --panel-output PATH
        Decide whether the panel still needs posting: ``should_post`` is
        false when any existing comment already carries the panel marker.

    handle-edit --event-path PATH
        Decide, from an ``issue_comment`` event payload and the
        ``PERMISSION`` environment variable, whether to dispatch. Outputs
        ``should_dispatch``, ``actions`` and ``workflows`` (both
        comma-separated, in the same order), ``pr_number`` and
        ``comment_id``. Always exits 0.

    reset --input PATH --actions benchmark [--status Running]
        Print the comment body with the given actions' checkboxes
        unchecked and their status lines set (default: Running).

    set-status --input PATH --action benchmark --status Success
        Print the comment body with one action's status line updated.
"""

import argparse
import json
import os
import re
import sys

PANEL_MARKER = "<!-- forma-actions-panel -->"
BOT_LOGIN = "github-actions[bot]"
TRUSTED_PERMISSIONS = {"admin", "maintain"}
STATUSES = {"Idle", "Running", "Success", "Failure"}

# Checkbox label -> workflow to dispatch and status line name. Add a new
# action here (plus its workflow_dispatch workflow) to extend the panel.
ACTIONS = {
    "benchmark": {"label": "Run benchmark on macOS", "workflow": "benchmark.yml", "status_name": "Benchmark"},
}


def panel_body():
    lines = [PANEL_MARKER, "## Actions", ""]
    for action in ACTIONS.values():
        lines.append(f"- [ ] {action['label']}")
    lines += ["", "## Status", ""]
    for action in ACTIONS.values():
        lines.append(f"- {action['status_name']}: Idle")
    return "\n".join(lines) + "\n"


def has_panel_marker(body):
    return PANEL_MARKER in (body or "")


def _checkbox_re(label):
    return re.compile(
        r"^([ \t]*[-*+][ \t]+)\[[xX]\]([ \t]+" + re.escape(label) + r"\b.*)$",
        re.MULTILINE | re.IGNORECASE,
    )


def checked_actions(body):
    body = body or ""
    return [
        key for key, action in ACTIONS.items() if _checkbox_re(action["label"]).search(body)
    ]


def uncheck_actions(body, actions):
    for key in actions:
        if key in ACTIONS:
            body = _checkbox_re(ACTIONS[key]["label"]).sub(
                lambda match: f"{match.group(1)}[ ]{match.group(2)}", body
            )
    return body


def set_status(body, action, status):
    if action not in ACTIONS or status not in STATUSES:
        return body
    name = re.escape(ACTIONS[action]["status_name"])
    return re.sub(
        r"^([ \t]*-[ \t]+" + name + r": ).*$",
        lambda match: f"{match.group(1)}{status}",
        body,
        flags=re.MULTILINE,
    )


def _emit(outputs):
    lines = [f"{key}={value}" for key, value in outputs.items()]
    print("\n".join(lines))
    github_output = os.environ.get("GITHUB_OUTPUT")
    if github_output:
        with open(github_output, "a", encoding="utf-8") as handle:
            handle.write("\n".join(lines) + "\n")


def _load_json(path):
    with open(path, encoding="utf-8") as handle:
        return json.load(handle)


def _load_event(args):
    event_path = args.event_path or os.environ.get("GITHUB_EVENT_PATH", "")
    if not event_path:
        print("pr-comment: no event payload (pass --event-path)", file=sys.stderr)
        return None
    return _load_json(event_path)


def cmd_post_panel(args):
    comments = _load_json(args.comments_file)
    already_posted = any(
        has_panel_marker(comment.get("body")) for comment in comments if isinstance(comment, dict)
    )
    if not already_posted:
        with open(args.panel_output, "w", encoding="utf-8") as handle:
            handle.write(panel_body())
    _emit({"should_post": "false" if already_posted else "true"})
    return 0


def _no_dispatch(reason):
    print(f"pr-comment: {reason}", file=sys.stderr)
    return {
        "should_dispatch": "false",
        "actions": "",
        "workflows": "",
        "pr_number": "",
        "comment_id": "",
    }


def cmd_handle_edit(args):
    event = _load_event(args)
    if event is None:
        return 2

    if event.get("action") != "edited":
        return _emit_result(_no_dispatch(f"unsupported issue_comment action {event.get('action')!r}"))
    issue = event.get("issue") or {}
    if not issue.get("pull_request"):
        return _emit_result(_no_dispatch("comment is not on a pull request"))
    if issue.get("state") != "open":
        return _emit_result(_no_dispatch("pull request is not open"))

    comment = event.get("comment") or {}
    user = comment.get("user") or {}
    sender = event.get("sender") or {}
    # The bot's own edits (resets) must never re-trigger a dispatch. Note:
    # comment.user is the comment's author (the bot); the person who
    # edited it is sender, which is also who the permission check covers.
    if sender.get("type") == "Bot":
        return _emit_result(_no_dispatch("comment was edited by a bot"))
    if user.get("login") != BOT_LOGIN:
        return _emit_result(_no_dispatch("comment is not the bot's panel comment"))
    if not has_panel_marker(comment.get("body")):
        return _emit_result(_no_dispatch("comment has no panel marker"))

    permission = os.environ.get("PERMISSION", "")
    if permission not in TRUSTED_PERMISSIONS:
        return _emit_result(
            _no_dispatch(f"permission {permission!r} is not trusted (need admin or maintain)")
        )

    actions = checked_actions(comment.get("body"))
    if not actions:
        return _emit_result(_no_dispatch("no action checkbox is checked"))

    return _emit_result(
        {
            "should_dispatch": "true",
            "actions": ",".join(actions),
            "workflows": ",".join(ACTIONS[key]["workflow"] for key in actions),
            "pr_number": str(issue.get("number", "")),
            "comment_id": str(comment.get("id", "")),
        }
    )


def _emit_result(outputs):
    _emit(outputs)
    return 0


def _read_body(path):
    if path:
        with open(path, encoding="utf-8") as handle:
            return handle.read()
    return sys.stdin.read()


def cmd_reset(args):
    actions = [part.strip() for part in args.actions.split(",") if part.strip()]
    body = _read_body(args.input)
    body = uncheck_actions(body, actions)
    for action in actions:
        body = set_status(body, action, args.status)
    sys.stdout.write(body)
    return 0


def cmd_set_status(args):
    if args.status not in STATUSES:
        print(f"pr-comment: unknown status {args.status!r}", file=sys.stderr)
        return 2
    sys.stdout.write(set_status(_read_body(args.input), args.action, args.status))
    return 0


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    subparsers = parser.add_subparsers(dest="command", required=True)

    post = subparsers.add_parser("post-panel", help="Decide whether to post the panel comment")
    post.add_argument("--comments-file", required=True, help="JSON array of existing PR comments")
    post.add_argument("--panel-output", required=True, help="Where to write the panel body")
    post.set_defaults(func=cmd_post_panel)

    handle = subparsers.add_parser("handle-edit", help="Decide whether an edit should dispatch")
    handle.add_argument("--event-path", help="Path to the event payload JSON")
    handle.set_defaults(func=cmd_handle_edit)

    reset = subparsers.add_parser("reset", help="Uncheck actions and set their status")
    reset.add_argument("--input", help="File containing the comment body")
    reset.add_argument("--actions", required=True, help="Comma-separated action keys")
    reset.add_argument("--status", default="Running", choices=sorted(STATUSES))
    reset.set_defaults(func=cmd_reset)

    status = subparsers.add_parser("set-status", help="Update one action's status line")
    status.add_argument("--input", help="File containing the comment body")
    status.add_argument("--action", required=True)
    status.add_argument("--status", required=True, choices=sorted(STATUSES))
    status.set_defaults(func=cmd_set_status)

    args = parser.parse_args(argv)
    return args.func(args)


if __name__ == "__main__":
    raise SystemExit(main())
