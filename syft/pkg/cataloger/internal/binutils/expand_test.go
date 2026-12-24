package binutils

import (
	"bytes"
	"testing"
	"text/template"

	"github.com/stretchr/testify/require"
)

// expand must give what text/template gave for every kind of template the classifiers use.
func TestExpandMatchesTextTemplate(t *testing.T) {
	values := map[string]string{"version": `3\.11`, "primary": "1.8.0", "update": "352", "odd": "{{.version}} $1"}
	for _, tmpl := range []string{
		"", "plain", "{{.primary}}", "update{{.update}}", "a{{ .version }}b{{.odd}}", "{{.missing}}",
		`(?m)\x00(?P<version>{{ .version }}[-._a-zA-Z0-9]*)\x00`,
	} {
		std, err := template.New("").Option("missingkey=zero").Parse(tmpl)
		require.NoError(t, err)
		var want bytes.Buffer
		require.NoError(t, std.Execute(&want, values))
		got, err := expand(tmpl, values)
		require.NoError(t, err)
		require.Equal(t, want.String(), got, tmpl)
	}
	for _, tmpl := range []string{"{{if .version}}x{{end}}", "{{.a.b}}", "{{ printf .version }}", "{{"} {
		_, err := expand(tmpl, values)
		require.Error(t, err, tmpl)
	}
}
