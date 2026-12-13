# Source: https://opencode.ai/config.json

<!-- Captured 2026-12-13 with ingest_url for Q6 of the 2026-12-12 topic (OpenCode's files on Windows).
     Publisher: OpenCode (opencode.ai); this is the JSON Schema (draft 2020-12) that S044 names as "the
     source of truth for available fields". The schema carries no version or date: published = undated.

     THIS FILE IS AN EXCERPT. The fetched schema is about 3,100 lines; only the definitions that bear on
     Q6 are reproduced below, VERBATIM (whitespace as fetched), each under a heading that gives its line
     range in the fetched file. Elisions inside an excerpt are marked "...". The full fetch was left by
     ingest_url at docs/web/https---opencode-ai-config-json-4358b6a9.md (ASCII-clean); re-fetch the URL
     to see the whole schema. What the excerpt shows:
       - V2 keys: "agents", "commands", "permissions", "instructions", "mcp.servers".
       - The V1 keys "agent", "command", "permission", "mode" and server entries placed directly under
         "mcp" are still accepted but marked "deprecated": true.
       - A local (stdio) MCP server: type "local" + command array required; cwd, environment, disabled,
         codemode, timeout, protocol, pool optional (V2); the deprecated V1 shape has "enabled" and a
         numeric timeout instead. -->

## Lines 3-11 (root)
```json
{
  "$schema": "https://json-schema.org/draft/2020-12/schema",
  "$id": "https://opencode.ai/config.json",
  "type": "object",
  "properties": {
    "$schema": {
      "type": "string",
      "description": "JSON schema reference for configuration validation"
    },
```

## Lines 91-94 and 136-142 (top-level "permissions" and "agents")
```json
    "permissions": {
      "$ref": "#/$defs/Permission.Ruleset",
      "description": "Ordered tool permission rules applied to agent tool use"
    },
...
    "agents": {
      "type": "object",
      "additionalProperties": {
        "$ref": "#/$defs/Config.AgentEncoded"
      },
      "description": "Named built-in agent overrides and custom agent definitions"
    },
```

## Lines 257-323 (top-level "mcp"; the "timeout" sub-object at 260-280 shown in full)
```json
    "mcp": {
      "type": "object",
      "properties": {
...
        "timeout": {
          "type": "object",
          "properties": {
            "startup": {
              "type": "integer",
              "maximum": 9007199254740991,
              "exclusiveMinimum": 0
            },
            "catalog": {
              "type": "integer",
              "maximum": 9007199254740991,
              "exclusiveMinimum": 0
            },
            "execution": {
              "type": "integer",
              "maximum": 9007199254740991,
              "exclusiveMinimum": 0
            }
          },
          "additionalProperties": false
        },
        "servers": {
          "type": "object",
          "additionalProperties": {
            "anyOf": [
              {
                "$ref": "#/$defs/Mcp.LocalConfigEncoded"
              },
              {
                "$ref": "#/$defs/Mcp.RemoteConfigEncoded"
              }
            ]
          }
        }
      },
      "additionalProperties": {
        "anyOf": [
          {
            "anyOf": [
              {
                "$ref": "#/$defs/McpLocalConfig"
              },
              {
                "$ref": "#/$defs/McpRemoteConfig"
              }
            ]
          },
          {
            "type": "object",
            "properties": {
              "enabled": {
                "type": "boolean"
              }
            },
            "required": [
              "enabled"
            ],
            "additionalProperties": false
          }
        ],
        "deprecated": true
      },
      "description": "MCP server configuration"
    },
```

## Lines 421-434 (top-level "commands" and "instructions")
```json
    "commands": {
      "type": "object",
      "additionalProperties": {
        "$ref": "#/$defs/Config.CommandEncoded"
      },
      "description": "Named slash command definitions"
    },
    "instructions": {
      "type": "array",
      "items": {
        "type": "string"
      },
      "description": "Additional paths or URLs supplying ambient instructions"
    },
```

## Lines 806-838 (deprecated V1 "command")
```json
    "command": {
      "type": "object",
      "additionalProperties": {
        "type": "object",
        "properties": {
          "template": {
            "type": "string"
          },
          "description": {
            "type": "string"
          },
          "agent": {
            "type": "string"
          },
          "model": {
            "type": "string",
            "$ref": "https://models.dev/model-schema.json#/$defs/Model"
          },
          "variant": {
            "type": "string"
          },
          "subtask": {
            "type": "boolean"
          }
        },
        "required": [
          "template"
        ],
        "additionalProperties": false
      },
      "description": "Command configuration, see https://opencode.ai/docs/commands",
      "deprecated": true
    },
```

## Lines 935-981 and 995-998 (deprecated V1 "mode", "agent", "permission")
```json
    "mode": {
      "type": "object",
      "properties": {
        "build": {
          "$ref": "#/$defs/AgentConfig"
        },
        "plan": {
          "$ref": "#/$defs/AgentConfig"
        }
      },
      "additionalProperties": {
        "$ref": "#/$defs/AgentConfig"
      },
      "description": "@deprecated Use `agent` field instead.",
      "deprecated": true
    },
    "agent": {
      "type": "object",
      "properties": {
        "plan": {
          "$ref": "#/$defs/AgentConfig"
        },
        "build": {
          "$ref": "#/$defs/AgentConfig"
        },
        "general": {
          "$ref": "#/$defs/AgentConfig"
        },
        "explore": {
          "$ref": "#/$defs/AgentConfig"
        },
        "title": {
          "$ref": "#/$defs/AgentConfig"
        },
        "summary": {
          "$ref": "#/$defs/AgentConfig"
        },
        "compaction": {
          "$ref": "#/$defs/AgentConfig"
        }
      },
      "additionalProperties": {
        "$ref": "#/$defs/AgentConfig"
      },
      "description": "Agent configuration, see https://opencode.ai/docs/agents",
      "deprecated": true
    },
...
    "permission": {
      "$ref": "#/$defs/PermissionConfig",
      "deprecated": true
    },
```

## Lines 1588-1632 ($defs "McpLocalConfig" - the deprecated V1 local-server shape)
```json
    "McpLocalConfig": {
      "type": "object",
      "properties": {
        "type": {
          "type": "string",
          "enum": [
            "local"
          ],
          "description": "Type of MCP server connection"
        },
        "command": {
          "type": "array",
          "items": {
            "type": "string"
          },
          "description": "Command and arguments to run the MCP server"
        },
        "cwd": {
          "type": "string",
          "description": "Working directory for the MCP server process. Relative paths resolve from the workspace directory."
        },
        "environment": {
          "type": "object",
          "additionalProperties": {
            "type": "string"
          },
          "description": "Environment variables to set when running the MCP server"
        },
        "enabled": {
          "type": "boolean",
          "description": "Enable or disable the MCP server on startup"
        },
        "timeout": {
          "exclusiveMinimum": 0,
          "type": "integer",
          "maximum": 9007199254740991,
          "description": "Timeout in ms for MCP server requests. Defaults to 5000 (5 seconds) if not specified."
        }
      },
      "required": [
        "type",
        "command"
      ],
      "additionalProperties": false
    },
```

## Lines 1800-1833 ($defs permission rule)
```json
    "Permission.Effect": {
      "type": "string",
      "enum": [
        "allow",
        "deny",
        "ask"
      ]
    },
    "Permission.Rule": {
      "type": "object",
      "properties": {
        "action": {
          "type": "string"
        },
        "resource": {
          "type": "string"
        },
        "effect": {
          "$ref": "#/$defs/Permission.Effect"
        }
      },
      "required": [
        "action",
        "resource",
        "effect"
      ],
      "additionalProperties": false
    },
    "Permission.Ruleset": {
      "type": "array",
      "items": {
        "$ref": "#/$defs/Permission.Rule"
      }
    },
```

## Lines 1834-1915 ($defs "Config.AgentEncoded" - the V2 agent entry; the model object form at 1842-1863 elided)
```json
    "Config.AgentEncoded": {
      "type": "object",
      "properties": {
        "model": {
          "anyOf": [
            {
              "$ref": "#/$defs/Config.ModelShort"
            },
            ...
          ]
        },
        "request": {
          "type": "object",
          "properties": {
            "headers": {
              "type": "object",
              "additionalProperties": {
                "type": "string"
              }
            },
            "body": {
              "type": "object"
            }
          },
          "additionalProperties": false
        },
        "system": {
          "type": "string"
        },
        "description": {
          "type": "string"
        },
        "mode": {
          "type": "string",
          "enum": [
            "subagent",
            "primary",
            "all"
          ]
        },
        "hidden": {
          "type": "boolean"
        },
        "color": {
          "type": "string",
          "pattern": "^#[0-9a-fA-F]{6}$"
        },
        "steps": {
          "type": "integer",
          "maximum": 9007199254740991,
          "exclusiveMinimum": 0
        },
        "disabled": {
          "type": "boolean"
        },
        "permissions": {
          "$ref": "#/$defs/Permission.Ruleset"
        }
      },
      "additionalProperties": false
    },
```

## Lines 1976-2048 ($defs "Mcp.Protocol" and "Mcp.LocalConfigEncoded" - the V2 local-server shape)
```json
    "Mcp.Protocol": {
      "type": "string",
      "enum": [
        "legacy",
        "auto",
        "2026-07-28"
      ],
      "description": "MCP protocol negotiation. \"auto\" (default) probes for the 2026-07-28 revision and falls back to legacy when the server does not support it. \"legacy\" opens with the initialize handshake and speaks protocol revisions up to 2025-11-25. \"2026-07-28\" requires that revision and fails otherwise."
    },
    "Mcp.LocalConfigEncoded": {
      "type": "object",
      "properties": {
        "type": {
          "type": "string",
          "enum": [
            "local"
          ]
        },
        "command": {
          "type": "array",
          "items": {
            "type": "string"
          }
        },
        "cwd": {
          "type": "string"
        },
        "environment": {
          "type": "object",
          "additionalProperties": {
            "type": "string"
          }
        },
        "disabled": {
          "type": "boolean"
        },
        "codemode": {
          "type": "boolean"
        },
        "timeout": {
          "type": "object",
          "properties": {
            "startup": {
              "type": "integer",
              "maximum": 9007199254740991,
              "exclusiveMinimum": 0
            },
            "catalog": {
              "type": "integer",
              "maximum": 9007199254740991,
              "exclusiveMinimum": 0
            },
            "execution": {
              "type": "integer",
              "maximum": 9007199254740991,
              "exclusiveMinimum": 0
            }
          },
          "additionalProperties": false
        },
        "protocol": {
          "$ref": "#/$defs/Mcp.Protocol"
        },
        "pool": {
          "type": "boolean"
        }
      },
      "required": [
        "type",
        "command"
      ],
      "additionalProperties": false
    },
```

## Lines 2153-2206 ($defs "Config.CommandEncoded" - the V2 command entry; the model object form elided)
```json
    "Config.CommandEncoded": {
      "type": "object",
      "properties": {
        "template": {
          "type": "string"
        },
        "description": {
          "type": "string"
        },
        "agent": {
          "type": "string"
        },
        "model": {
          "anyOf": [
            {
              "$ref": "#/$defs/Config.ModelShort"
            },
            ...
          ]
        },
        "subagent": {
          "type": "boolean"
        },
        "subtask": {
          "type": "boolean",
          "description": "Deprecated alias for subagent."
        }
      },
      "required": [
        "template"
      ],
      "additionalProperties": false
    },
```
