import {route} from "./shelf";
import panel from "./panel.html?raw";

export default {
  fetch(request: Request, env: { DB: D1Database }) {
    return route(request, env.DB, panel);
  },
};
