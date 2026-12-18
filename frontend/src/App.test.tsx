import { describe, expect, it } from "vitest";
import { App } from "./App";

describe("App", () => {
  it("renders title text", () => {
    const el = App();
    expect(el.props.children).toBe("CI/CD Pipeline Ready");
  });
});
