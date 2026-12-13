# S024 - Ollama docs: Tool calling (capability page, incl. tool calling with streaming)

- URL: https://docs.ollama.com/capabilities/tool-calling
- Publisher: Ollama (docs.ollama.com, the project's own documentation site, Capabilities section)
- Fetched: 2026-12-13 (ingest_url)
- Published: undated - the page shows no date or version.
- Capture note: the page was HTML; ingest_url extracted the visible text. ABRIDGED on purpose: all
  prose and section headings are kept word for word; of the code samples, only the single-tool cURL
  pair and the Python "Tool calling with streaming" loop are kept, and the remaining Python and
  JavaScript samples (single tool, parallel, agent loop, functions as tools) are summarized in
  brackets. The site navigation line and a keyboard-shortcut glyph were dropped; curly quotes were
  replaced by straight ones and the degree sign by " C".

## Page text

Ollama supports tool calling (also known as function calling) which allows a model to invoke tools
and incorporate their results into its replies.

### Calling a single tool

Invoke a single tool and include its response in a follow-up request.

Also known as "single-shot" tool calling.

    curl -s http://localhost:11434/api/chat -H "Content-Type: application/json" -d '{
      "model": "qwen3",
      "messages": [{"role": "user", "content": "What is the temperature in New York?"}],
      "stream": false,
      "tools": [
        {
          "type": "function",
          "function": {
            "name": "get_temperature",
            "description": "Get the current temperature for a city",
            "parameters": {
              "type": "object",
              "required": ["city"],
              "properties": {
                "city": {"type": "string", "description": "The name of the city"}
              }
            }
          }
        }
      ]
    }'

Generate a response with a single tool result

    curl -s http://localhost:11434/api/chat -H "Content-Type: application/json" -d '{
      "model": "qwen3",
      "messages": [
        {"role": "user", "content": "What is the temperature in New York?"},
        {
          "role": "assistant",
          "tool_calls": [
            {
              "type": "function",
              "function": {
                "index": 0,
                "name": "get_temperature",
                "arguments": {"city": "New York"}
              }
            }
          ]
        },
        {"role": "tool", "tool_name": "get_temperature", "content": "22 C"}
      ],
      "stream": false
    }'

[Python and JavaScript versions follow: install the SDK (pip install ollama -U / uv add ollama;
npm i ollama / bun i ollama), call chat with tools and think=True, append the assistant message,
run the first tool call - commented "only recommended for models which only return a single tool
call" - append a role "tool" message with tool_name and content, and call chat again.]

### Parallel tool calling

Request multiple tool calls in parallel, then send all tool responses back to the model.

[cURL, Python and JavaScript samples: two tools (get_temperature, get_conditions) for two cities;
the assistant message carries four tool_calls with function.index 0 to 3, followed by four role
"tool" messages, one per call, in the same order.]

### Multi-turn tool calling (Agent loop)

An agent loop allows the model to decide when to invoke tools and incorporate their results into
its replies.

It also might help to tell the model that it is in a loop and can make multiple tool calls.

[Python and JavaScript samples: a while loop that calls chat with tools and think=True, appends the
response, runs every tool call and appends its result as a role "tool" message, and ends when the
response has no tool calls.]

### Tool calling with streaming

When streaming, gather every chunk of thinking, content, and tool_calls, then return those fields
together with any tool results in the follow-up request.

    from ollama import chat


    def get_temperature(city: str) -> str:
      """Get the current temperature for a city

      Args:
        city: The name of the city

      Returns:
        The current temperature for the city
      """
      temperatures = {
        'New York': '22 C',
        'London': '15 C',
      }
      return temperatures.get(city, 'Unknown')


    messages = [{'role': 'user', 'content': "What is the temperature in New York?"}]

    while True:
      stream = chat(
        model='qwen3',
        messages=messages,
        tools=[get_temperature],
        stream=True,
        think=True,
      )

      thinking = ''
      content = ''
      tool_calls = []

      done_thinking = False
      # accumulate the partial fields
      for chunk in stream:
        if chunk.message.thinking:
          thinking += chunk.message.thinking
          print(chunk.message.thinking, end='', flush=True)
        if chunk.message.content:
          if not done_thinking:
            done_thinking = True
            print('\n')
          content += chunk.message.content
          print(chunk.message.content, end='', flush=True)
        if chunk.message.tool_calls:
          tool_calls.extend(chunk.message.tool_calls)
          print(chunk.message.tool_calls)

      # append accumulated fields to the messages
      if thinking or content or tool_calls:
        messages.append({'role': 'assistant', 'thinking': thinking, 'content': content, 'tool_calls': tool_calls})

      if not tool_calls:
        break

      for call in tool_calls:
        if call.function.name == 'get_temperature':
          result = get_temperature(**call.function.arguments)
        else:
          result = 'Unknown tool'
        messages.append({'role': 'tool', 'tool_name': call.function.name, 'content': result})

[A JavaScript version of the same loop follows.]

This loop streams the assistant response, accumulates partial fields, passes them back together,
and appends the tool results so the model can complete its answer.

### Using functions as tools with Ollama Python SDK

The Python SDK automatically parses functions as a tool schema so we can pass them directly.
Schemas can still be passed if needed.

[Python sample: pass available_functions.values() directly as tools, with think=True.]
