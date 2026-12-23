// Sends the misspelled domain to the real one, keeping the path.
export default {
  fetch(request) {
    const { pathname, search } = new URL(request.url);
    return Response.redirect("https://scarabthief.com" + pathname + search, 301);
  },
};
