# Source: https://huggingface.co/api/models/Qwen/Qwen4-35B-A3B

<!-- Capture notes (added by the research agent, 2026-12-13):
     - The Hugging Face Hub's machine-readable record of the publisher's repository Qwen/Qwen4-35B-A3B
       (owner "Qwen"). The parameter count is computed by the Hub from the safetensors files the
       publisher uploaded; it is not a sentence the publisher wrote.
     - Fetched 2026-12-13 with ingest_url. `published` 2026-12-08 is the record's lastModified.
     - EXCERPT, not verbatim: the "spaces" list (about 55 third-party Space ids, i.e. user names)
       was REMOVED as personal data; the 33 weight-shard file names are collapsed into one line;
       the widget example prompts, download and like counts are omitted. Every value kept is
       copied as printed. -->

| field | value |
|---|---|
| id | Qwen/Qwen4-35B-A3B |
| author | Qwen |
| createdAt | 2026-12-03T02:45:46.000Z |
| lastModified | 2026-12-08T06:25:25.000Z |
| sha | c93e56b88723044caa5fb44d752795e41f7a0cc8 |
| private / gated / disabled | false / false / false |
| pipeline_tag | image-text-to-text |
| library_name | transformers |
| tags | transformers, safetensors, qwen4_moe, image-text-to-text, license:apache-2.0, eval-results, endpoints_compatible, region:us |
| cardData.license | apache-2.0 |
| config.architectures | Qwen4MoeForConditionalGeneration |
| config.model_type | qwen4_moe |
| config.tokenizer_config | bos_token null, eos_token `<|im_end|>`, unk_token null, pad_token `<|endoftext|>` |
| transformersInfo | auto_model AutoModelForMultimodalLM, processor AutoProcessor |
| safetensors.parameters | BF16: 56823261808 ; I64: 35 |
| safetensors.total | 56823261843 |
| usedStorage | 123414920324 (bytes, all revisions of the repository) |

Files in the repository (siblings):
.gitattributes, LICENSE, README-tokenizer.md, README.md, config.json, configuration.json,
encoding_qwen4.py, generation_config.json, model-00001-of-00033.safetensors ...
model-00033-of-00033.safetensors (33 shards), model.safetensors.index.json,
preprocessor_config.json, processing_qwen4.py, processor_config.json, qwen4_detector.py,
tiktoken.model, tokenization_qwen4.py, tokenizer-compat/chat_template.jinja,
tokenizer-compat/merges.txt, tokenizer-compat/tokenizer.json,
tokenizer-compat/tokenizer_config.json, tokenizer-compat/vocab.json, tokenizer_config.json,
video_preprocessor_config.json
