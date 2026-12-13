# S023 - Ollama docs: API reference, POST /api/chat (the think parameter)

- URL: https://docs.ollama.com/api/chat
- Publisher: Ollama (docs.ollama.com, the project's own documentation site, API Reference section;
  the page is rendered from the site's OpenAPI spec)
- Fetched: 2026-12-13 (ingest_url)
- Published: undated - the page shows no date or version (the "created_at" value in its example
  response, 2025-10-17, belongs to the sample, not to the page).
- Capture note: the page was HTML; ingest_url extracted the visible text as one run-on line. The
  parameter table is re-laid out below as a list with the same words; collapsed "Show child
  attributes" sections were NOT expanded by the fetch, so child fields of messages, tools, options
  and message are not in this capture. The example request and response appeared twice and are kept
  once. Nothing else was changed.

## Page text

POST /api/chat

### Example request (cURL, Default)

    curl http://localhost:11434/api/chat -d '{
      "model": "gemma4",
      "messages": [
        {
          "role": "user",
          "content": "why is the sky blue?"
        }
      ]
    }'

### Example response (200)

    {
      "model": "gemma4",
      "created_at": "2025-10-17T23:14:07.414671Z",
      "message": {
        "role": "assistant",
        "content": "Hello! How can I help you today?"
      },
      "done": true,
      "done_reason": "stop",
      "total_duration": 174560334,
      "load_duration": 101397084,
      "prompt_eval_count": 11,
      "prompt_eval_duration": 13074791,
      "eval_count": 18,
      "eval_duration": 52479709
    }

### Body (application/json)

- model - string, required - Model name
- messages - object[], required - Chat history as an array of message objects (each with a role and
  content) [child attributes collapsed]
- tools - object[] - Optional list of function tools the model may call during the chat [child
  attributes collapsed]
- format - enum<string> | object - Format to return a response in. Can be json or a JSON schema.
  Available options: json
- options - object - Runtime options that control text generation [child attributes collapsed]
- stream - boolean - default: true
- think - boolean | string - Controls a model's thinking output. Use /api/show to discover the
  supported values and default for the selected model. true requests thinking, false requests no
  thinking output, and null uses the model default. String values are model-defined; supported
  names must match /api/show exactly. Numbers are not supported.
- keep_alive - string | number - Model keep-alive duration (for example 5m or 0 to unload
  immediately)
- logprobs - boolean - Whether to return log probabilities of the output tokens
- top_logprobs - integer - Number of most likely tokens to return at each token position when
  logprobs are enabled

### Response 200 (application/json) - Chat response

- model - string - Model name used to generate this message
- created_at - string<date-time> - Timestamp of response creation (ISO 8601)
- message - object [child attributes collapsed]
- done - boolean - Indicates whether the chat response has finished
- done_reason - string - Reason the response finished
- total_duration - integer - Total time spent generating in nanoseconds
- load_duration - integer - Time spent loading the model in nanoseconds
- prompt_eval_count - integer - Number of tokens in the prompt
- prompt_eval_cached_count - integer - Number of prompt tokens read from the cache
- prompt_eval_duration - integer - Time spent evaluating uncached prompt tokens in nanoseconds
- eval_count - integer - Number of tokens generated in the response
- eval_duration - integer - Time spent generating tokens in nanoseconds
- logprobs - object[] - Log probability information for the generated tokens when logprobs are
  enabled [child attributes collapsed]
