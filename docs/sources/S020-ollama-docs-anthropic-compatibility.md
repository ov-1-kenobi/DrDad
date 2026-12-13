# S020 - Ollama docs: Anthropic compatibility (/v1/messages)

- URL: https://docs.ollama.com/api/anthropic-compatibility
- Publisher: Ollama (docs.ollama.com, the project's own documentation site, API Reference section)
- Fetched: 2026-12-13 (ingest_url)
- Published: undated - the page shows no date or version.
- Capture note: the page was HTML; ingest_url extracted the visible text. The site navigation line
  and a keyboard-shortcut glyph were dropped; the two tables at the end ("Not supported", "Partial
  support") were flattened by the extractor and are re-laid out below as lists with the same words;
  curly apostrophes were replaced by straight ones. The JavaScript duplicates of the Python
  examples were dropped (the cURL and Python ones are kept). The placeholder "your_api_key" in the
  page is the page's own placeholder, not a credential. Nothing else was changed.

## Page text

Connect Anthropic clients and tools such as Claude Code to Ollama. Ollama supports a subset of the
Anthropic Messages API.

### Direct cloud access

Set your API key in OLLAMA_API_KEY. No Ollama installation required.

    export OLLAMA_API_KEY="your_api_key"

Send a request with bearer authentication:

    curl https://ollama.com/v1/messages \
      -H "Authorization: Bearer $OLLAMA_API_KEY" \
      -H "Content-Type: application/json" \
      -H "anthropic-version: 2023-06-01" \
      -d '{
        "model": "gemma4:31b",
        "max_tokens": 1024,
        "messages": [
          { "role": "user", "content": "Say hello in one sentence." }
        ]
      }'

Read text blocks from content. You can also send your Ollama API key in x-api-key. A valid
Authorization credential takes precedence. If the header is missing or empty, or the credential is
invalid, Ollama tries x-api-key.

Compatible models support messages, streaming, and function calling. Tool-choice controls, deferred
tools, and hosted web search are not fully supported.

### Local server usage

These examples connect to your local Ollama server. Use ollama as the placeholder API key. To use
cloud models through this server, sign in to Ollama.

#### Environment variables

To use Ollama with tools that expect the Anthropic API (like Claude Code), set these environment
variables:

    export ANTHROPIC_AUTH_TOKEN=ollama  # required but ignored
    export ANTHROPIC_BASE_URL=http://localhost:11434

#### Simple /v1/messages example

    import anthropic

    client = anthropic.Anthropic(
        base_url='http://localhost:11434',
        api_key='ollama',  # required but ignored
    )

    message = client.messages.create(
        model='qwen3-coder',
        max_tokens=1024,
        messages=[
            {'role': 'user', 'content': 'Hello, how are you?'}
        ]
    )
    print(message.content[0].text)

    curl -X POST http://localhost:11434/v1/messages \
    -H "Content-Type: application/json" \
    -H "x-api-key: ollama" \
    -H "anthropic-version: 2023-06-01" \
    -d '{
      "model": "qwen3-coder",
      "max_tokens": 1024,
      "messages": [{ "role": "user", "content": "Hello, how are you?" }]
    }'

#### Streaming example

    import anthropic

    client = anthropic.Anthropic(
        base_url='http://localhost:11434',
        api_key='ollama',
    )

    with client.messages.stream(
        model='qwen3-coder',
        max_tokens=1024,
        messages=[{'role': 'user', 'content': 'Count from 1 to 10'}]
    ) as stream:
        for text in stream.text_stream:
            print(text, end='', flush=True)

    curl -X POST http://localhost:11434/v1/messages \
    -H "Content-Type: application/json" \
    -d '{
      "model": "qwen3-coder",
      "max_tokens": 1024,
      "stream": true,
      "messages": [{ "role": "user", "content": "Count from 1 to 10" }]
    }'

#### Tool calling example

    curl -X POST http://localhost:11434/v1/messages \
    -H "Content-Type: application/json" \
    -d '{
      "model": "qwen3-coder",
      "max_tokens": 1024,
      "tools": [
        {
          "name": "get_weather",
          "description": "Get the current weather in a location",
          "input_schema": {
            "type": "object",
            "properties": {
              "location": {
                "type": "string",
                "description": "The city and state"
              }
            },
            "required": ["location"]
          }
        }
      ],
      "messages": [{ "role": "user", "content": "What is the weather in San Francisco?" }]
    }'

(The Python version of this example iterates message.content and prints each block whose type is
tool_use, with its name and input.)

### Using with Claude Code

See the Claude Code guide for Ollama Launch and direct cloud setup.

### Endpoints

/v1/messages

#### Supported features

- Messages
- Streaming
- System prompts
- Multi-turn conversations
- Vision (images)
- Tools (function calling)
- Tool results
- Thinking/extended thinking

#### Supported request fields

- model
- max_tokens
- messages
  - Text content
  - Image content (base64)
  - Array of content blocks
  - tool_use blocks
  - tool_result blocks (including tool_reference blocks from client-side tool search)
  - thinking blocks
- system (string or array)
- stream
- temperature
- top_p
- top_k
- stop_sequences
- tools
  - defer_loading (a deferred tool is offered to the model only after a tool_reference loads it)
- thinking
- output_config
  - effort (model-defined names)
- tool_choice
- metadata

#### Supported response fields

- id
- type
- role
- model
- content (text, tool_use, thinking blocks)
- stop_reason (end_turn, max_tokens, tool_use)
- usage (input_tokens, output_tokens)

#### Streaming events

- message_start
- content_block_start
- content_block_delta (text_delta, input_json_delta, thinking_delta)
- content_block_stop
- message_delta
- message_stop
- ping
- error

Use /api/show to discover a model's supported thinking values and default. thinking.type: "enabled"
and "disabled" act as explicit on/off controls. Models that cannot disable thinking use their lowest
supported level for "disabled". When a model uses its metadata to resolve named levels, supported
output_config.effort names are applied exactly and unsupported names resolve to the model default.
Models without metadata keep the existing compatibility behavior, which trims and lowercases effort
names and maps "xhigh" to "high".

### Models

Ollama supports both local and cloud models. See the currently supported models here.

#### Local models

Pull a local model before use:

    ollama pull qwen3-coder

#### Cloud models

Browse the cloud model catalog. Through a signed-in Ollama server, use a cloud name such as
gemma4:cloud without a separate pull. For direct cloud requests, use the hosted identifier, such as
gemma4:31b.

#### Default model names on a local server

For tooling that relies on default Anthropic model names such as claude-3-5-sonnet, use ollama cp to
copy an existing model name:

    ollama cp qwen3-coder claude-3-5-sonnet

Afterwards, this new model name can be specified in the model field (example request to
http://localhost:11434/v1/messages with "model": "claude-3-5-sonnet").

### Differences from the Anthropic API

#### Behavior differences

- The local server does not validate API keys. Direct cloud inference requires a valid Ollama API
  key.
- The hosted endpoint rejects anthropic-version values older than 2023-06-01. Use 2023-06-01 in
  requests.
- Token counts are approximations based on the underlying model's tokenizer

#### Not supported

The following Anthropic API features are not currently supported:

| Feature | Description |
|---|---|
| /v1/messages/count_tokens | Token counting endpoint |
| tool_choice | Forcing specific tool use or disabling tools |
| metadata | Request metadata (user_id) |
| Prompt caching | cache_control blocks for caching prefixes |
| Batches API | /v1/messages/batches for async batch processing |
| Citations | citations content blocks |
| PDF support | document content blocks with PDF files |
| Server-sent errors | error events during streaming (errors return HTTP status) |

#### Partial support

| Feature | Status |
|---|---|
| Image content | Base64 images supported; URL images not supported |
| Extended thinking | Basic support; budget_tokens accepted but not enforced |

## Capture observation (not page text)

The page lists `tool_choice` and `metadata` under "Supported request fields" AND under "Not
supported"; it also lists `error` under "Streaming events" while "Not supported" says errors during
streaming return an HTTP status instead. The page does not say which statement wins.
