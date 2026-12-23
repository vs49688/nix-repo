{ pi-coding-agent }:

pi-coding-agent.overrideAttrs (previous: {
  patches = (previous.patches or [ ]) ++ [
    ./durable-compaction-messages.patch
    ./preserve-mid-conversation-system-messages.patch
  ];
})
