import { Plugin } from "@opencode/plugin/tui"
import { Show } from "solid-js"

export default Plugin.define({
  id: "local.session-title",
  setup(context) {
    context.ui.slot({
      append: "prompt.footer.status",
      render: (props) => (
        <Show when={props.sessionID}>
          {(sessionID) => (
            <text
              fg={context.theme.text.feedback.info.base}
              wrapMode="none"
              truncate
              flexShrink={1}
            >
              {context.data.session.get(sessionID())?.title}
            </text>
          )}
        </Show>
      ),
    })
  },
})
