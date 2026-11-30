export interface SlashCommandDef {
  name: string;
  usage: string;
  description: string;
}

export const SLASH_COMMANDS: SlashCommandDef[] = [
  { name: '/help', usage: '/help', description: 'Show commands and keyboard shortcuts' },
  { name: '/status', usage: '/status', description: 'Probe Inkling server health, KV slots & Arboris hits' },
  { name: '/tools', usage: '/tools', description: 'List all available agent tools' },
  { name: '/agents', usage: '/agents', description: 'List active and completed Inkling subagents' },
  { name: '/tasks', usage: '/tasks', description: 'Show current session task checklist' },
  { name: '/memory', usage: '/memory [key]', description: 'Show persistent cross-session memories' },
  { name: '/endpoint', usage: '/endpoint [url]', description: 'Show or switch the Inkling HTTP endpoint' },
  { name: '/provider', usage: '/provider [inkling|gemini]', description: 'Switch backend between Inkling (default) and Gemini' },
  { name: '/model', usage: '/model [id]', description: 'Show or switch the active model ID' },
  { name: '/skills', usage: '/skills', description: 'List Omega Harness skills and active pins' },
  { name: '/skill', usage: '/skill <name>', description: 'Pin or unpin a skill in the system prompt' },
  { name: '/mode', usage: '/mode [default|auto-edit|yolo|omega-only]', description: 'Switch tool approval / guard mode' },
  { name: '/pin', usage: '/pin', description: 'Show omega-harness PIN and local omc status' },
  { name: '/compile', usage: '/compile <file.om>', description: 'Compile an .om file locally with omc' },
  { name: '/run', usage: '/run <file.om>', description: 'Compile and run an .om file locally' },
  { name: '/inspect', usage: '/inspect [file]', description: 'Scan .om, verify .omp capsule, or audit logs via omega-inspector' },
  { name: '/compact', usage: '/compact', description: 'Compact conversation history to free context' },
  { name: '/resume', usage: '/resume [name]', description: 'Resume saved conversation session (default: latest)' },
  { name: '/clear', usage: '/clear', description: 'Clear conversation history and transcript' },
  { name: '/stats', usage: '/stats', description: 'Show session token usage and tool stats' },
  { name: '/auth', usage: '/auth [key]', description: 'Show or set bearer/Gemini API key' },
  { name: '/exit', usage: '/exit', description: 'Exit Ω Omega Harness CLI' },
  { name: '/quit', usage: '/quit', description: 'Exit Ω Omega Harness CLI' },
];

export function matchSlashCommands(input: string): SlashCommandDef[] {
  const trimmed = input.trimStart();
  if (!trimmed.startsWith('/')) return [];
  const token = trimmed.split(/\s+/)[0].toLowerCase();
  if (trimmed.includes(' ')) return [];
  return SLASH_COMMANDS.filter((c) => c.name.startsWith(token));
}
