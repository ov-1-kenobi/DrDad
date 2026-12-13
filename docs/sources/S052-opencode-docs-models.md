# Source: https://opencode.ai/docs/models/

<!-- Captured 2026-12-13 with ingest_url for Q7 of the 2026-12-12 topic (OpenCode's sub-agents and
     permissions): how a model and a variant (reasoning effort) are selected per session, run, agent
     and command. Publisher: OpenCode documentation site (opencode.ai). Page carries no date:
     published = undated.

     THIS FILE IS AN EXCERPT. Reproduced as fetched: Select, Runs, Defaults, Variants, Options,
     Aliases (first part), Local -> Ollama, References, Caveats. OMITTED (marked "[omitted]" below):
     Free models, the Reasoning-field, Prompt caching, Cache lifetime and Compatibility sections
     (provider wire-format quirks, not per-agent selection), LM Studio, vLLM and the generic
     Compatible-server example. Re-fetch the URL for the whole page.
     Transcription notes: navigation text and Copy-button labels dropped; tables re-laid as
     "a | b" rows; non-ASCII replaced with ASCII (curly apostrophes -> '). -->

Models

Choose a model for the current session with /models:
/models

OpenCode lists models from models.dev, provider integrations, and your configuration. The selector
only shows enabled models whose provider is available in the current project. Connect providers in
Providers.

## Select
Pick an entry from /models instead of guessing its provider or model ID. The selection applies to the current session
and does not change your configuration.
anthropic/claude-sonnet-5-5

Availability is project-specific:
- The model must be enabled.
- Its provider must be available in the current project.
- Credentials and configuration from another project do not carry over automatically.

## Runs
Use --model to choose a model for one command-line run without changing the configured default:
opencode run --model anthropic/claude-sonnet-5-5 "Refactor parseToken"
Agents and commands can also choose their own model. See Agents and Commands.

## Defaults
Set model in opencode.json or opencode.jsonc to choose the default for new work:
{
  "$schema": "https://opencode.ai/config.json",
  "model": "anthropic/claude-sonnet-5-5",
}
The configured model becomes the catalog default when it is enabled and its provider is available. Otherwise, OpenCode
falls back to the newest available supported model.

- A model already selected for a session takes precedence over the configured default.
- Switching a session's model does not rewrite the config file.
- The root model currently retains only the default provider and model, not a variant.

See Config for configuration locations and precedence.

## Free models
[omitted]

## Variants
Variants are named options for one model, often used for reasoning effort or token budgets. Add #variant when selecting
one for a run, session, agent, or command:
opencode run --model openai/gpt-6.1-sol#high "Review this migration plan"

Variant names come from the selected model's current catalog metadata. Names such as low, high, and max are not
available for every model, and an unknown variant produces a model-resolution error.

Define new variants, or replace catalog variants with the same ID, in the model's variants array:
{
  "$schema": "https://opencode.ai/config.json",
  "providers": {
    "openai": {
      "models": {
        "gpt-6.1-sol": {
          "settings": {
            "reasoningEffort": "medium",
          },
          "variants": [
            {
              "id": "fast",
              "settings": {
                "reasoningEffort": "low",
              },
            },
            {
              "id": "deep",
              "settings": {
                "reasoningEffort": "high",
                "reasoningSummary": "auto",
              },
            },
          ],
        },
      },
    },
  },
}

Each variant can contain settings, headers, and body. Its values are applied after provider and model values.
To replace a model's reasoning variants, describe its reasoning controls in capabilities.reasoning, using the
models.dev v2 shape. OpenCode builds the variants for the model's package from them:
{
  "providers": {
    "openai": {
      "models": {
        "gpt-6.1-sol": {
          "capabilities": {
            "reasoning": {
              "supported": true,
              "effort": ["low", "medium", "high"],
            },
          },
        },
      },
    },
  },
}

Field     | Purpose
supported | Whether the model reasons. false, or true without controls, adds no variants.
toggle    | Adds a none variant that turns reasoning off.
effort    | Effort levels to offer. default keeps the provider default and adds no variant.
budget    | Optional min and max thinking tokens. Ignored when effort is set.

Variants listed in variants are applied on top of the ones built from capabilities.reasoning.

## Options
Provider and model entries can customize requests with settings, headers, and body:
{
  "providers": {
    "openai": {
      "settings": {
        "baseURL": "https://api.example.com/v1",
      },
      "headers": {
        "X-Team": "platform",
      },
      "models": {
        "gpt-6.1-sol": {
          "settings": {
            "reasoningEffort": "high",
          },
          "body": {
            "store": false,
          },
        },
      },
    },
  },
}

Field    | Purpose
settings | Provider-package options such as baseURL or reasoningEffort.
headers  | Additional HTTP request headers.
body     | Provider-specific request body fields.

OpenCode applies provider values first, model values second, and the selected variant last.
- Nested settings and body objects are merged.
- Later arrays and scalar values replace earlier values.
- Header names are matched case-insensitively.
- Options are provider-specific and may be ignored or rejected by another provider package.

## Aliases
Use modelID to give an API model a friendlier catalog ID:
{
  "$schema": "https://opencode.ai/config.json",
  "model": "openai/coding-default",
  "providers": {
    "openai": {
      "models": {
        "coding-default": {
          "modelID": "gpt-6.1-sol",
          "name": "Coding default",
          "capabilities": {
            "tools": true,
            "freeform": ["text", "lark"],
            "input": ["text", "image"],
            "output": ["text"],
          },
          "limit": {
            "context": 200000,
            "output": 32000,
          },
        },
      },
    },
  },
}
Here, openai/coding-default is the selectable reference and gpt-6.1-sol is sent to the provider. For a model that is not
already in the catalog, OpenCode assumes:
- JSON tool support, text and image input, and text output. No freeform tool input unless capabilities.freeform lists the format.
- A 200,000-token context limit and 32,000-token output limit.
- An unspecified input limit.
[rest of Aliases omitted]

## Reasoning / Prompt caching / Cache lifetime / Compatibility
[omitted]

## Local
OpenCode automatically discovers models from Ollama, LM Studio, and vLLM at their default local addresses. You can also
configure any OpenAI-compatible server manually.
ollama/gemma3:4b
lmstudio/google/gemma-4-26b-a4b
vllm/Qwen/Qwen3-Coder-30B-A3B-Instruct

### Ollama
With Ollama listening at http://127.0.0.1:11434, select a discovered model with the ollama provider ID:
{
  "$schema": "https://opencode.ai/config.json",
  "model": "ollama/gemma3:4b",
}
OpenCode refreshes the inventory in the background and reads context, vision, and tool-use capabilities from Ollama.
Embedding-only models are excluded.
For another host or port, set Ollama's OpenAI-compatible URL. Discovery still uses the native Ollama API at the same
path prefix:
{
  "providers": {
    "ollama": {
      "settings": {
        "baseURL": "http://127.0.0.1:5678/v1",
        "apiKey": "{env:OLLAMA_API_KEY}",
      },
    },
  },
}
- Omit apiKey when the endpoint does not require bearer authentication.
- Disable discovery with "plugins": ["-opencode.provider.ollama"].

### LM Studio / vLLM / Compatible
[omitted]

## References
Model selectors use provider/model with an optional #variant:
openai/gpt-6.1-sol
openai/gpt-6.1-sol#high
openrouter/anthropic/claude-sonnet-5.5#high

Part     | Rule
Provider | Ends at the first /; cannot contain / or #.
Model    | May contain additional / characters; cannot contain #.
Variant  | Follows # when present.
Casing   | Provider and model IDs are case-sensitive.

Use catalog IDs rather than provider display names. Root, agent, and command model fields accept the string form above
or an expanded object:
{
  "model": {
    "providerID": "openrouter",
    "model": "anthropic/claude-sonnet-5.5",
  },
}
The expanded form is useful for generated or programmatic configuration.

## Caveats
Keep these rules in mind when configuring models:
{
  "model": "openai/gpt-6.1-sol"
}
- A selector object uses model; a provider catalog entry uses modelID for the ID sent to the provider.
- Although the root selection shape accepts a variant, the V2 catalog default does not retain it. Select variants for a
  session, run, agent, or command instead.
- Model options are provider-specific. Another provider package may ignore or reject them.
- Catalog data, credentials, and configuration are location-scoped. A model available in one project may be unavailable
  in another.
- Configuration files normally reload automatically. A model request already in progress keeps the settings it started
  with.
