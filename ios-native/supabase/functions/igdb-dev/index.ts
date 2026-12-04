// Dev entry point of the IGDB proxy. All logic lives in ../_shared/.
import { createHandler } from "../_shared/handler.ts";

Deno.serve(createHandler({ functionName: "igdb-dev" }));
