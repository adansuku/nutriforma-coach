// A repeated query param (`?token=a&token=b`) reaches the route as an array:
// the first value counts.
export function firstParam(value: string | string[] | undefined): string {
  return (Array.isArray(value) ? value[0] : value) ?? '';
}
