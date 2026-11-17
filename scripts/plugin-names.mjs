import fs from "node:fs"
import YAML from "yaml"

const config = YAML.parse(fs.readFileSync("quartz.config.yaml", "utf8"))
for (const plugin of config.plugins) {
  if (plugin.enabled === false) continue
  const source = plugin.source
  const name = typeof source === "object" ? source.name : source.split("/").at(-1).split("#")[0]
  if (!name) throw new Error(`Cannot determine plugin name: ${JSON.stringify(source)}`)
  console.log(name)
}
