"""Call the gateway with the OpenAI SDK.
Usage: python scripts/test_call.py <team-key> <model> "prompt"
"""
import sys
import time

from openai import APIStatusError, OpenAI

key, model, prompt = sys.argv[1], sys.argv[2], sys.argv[3]
client = OpenAI(api_key=key, base_url="http://localhost:4000")

start = time.time()
try:
    resp = client.chat.completions.create(
        model=model,
        messages=[{"role": "user", "content": prompt}],
        max_tokens=1500,
    )
except APIStatusError as e:
    print(f"DENIED / ERROR  HTTP {e.status_code}: {e.message}")
    sys.exit(1)

print(resp.choices[0].message.content)
print("---")
print(f"model={resp.model} latency={time.time() - start:.2f}s "
      f"tokens_in={resp.usage.prompt_tokens} tokens_out={resp.usage.completion_tokens}")
