package binutils

import (
	"fmt"
	"reflect"
	"regexp"
	"strings"

	"github.com/anchore/packageurl-go"
	"github.com/anchore/syft/internal/log"
	"github.com/anchore/syft/syft/cpe"
	"github.com/anchore/syft/syft/file"
	"github.com/anchore/syft/syft/pkg"
)

var emptyPURL = packageurl.PackageURL{}

func NewClassifierPackage(classifier Classifier, location file.Location, matchMetadata map[string]string, catalogerName string) *pkg.Package {
	version, ok := matchMetadata["version"]
	if !ok {
		return nil
	}

	update := matchMetadata["update"]

	var cpes []cpe.CPE
	for _, c := range classifier.CPEs {
		c.Attributes.Version = templatedUpdate(c.Attributes.Version, matchMetadata, version)
		c.Attributes.Update = templatedUpdate(c.Attributes.Update, matchMetadata, update)
		cpes = append(cpes, c)
	}

	p := pkg.Package{
		Name:    classifier.Package,
		Version: version,
		Locations: file.NewLocationSet(
			location.WithAnnotation(pkg.EvidenceAnnotationKey, pkg.PrimaryEvidenceAnnotation),
		),
		Type:    classifier.PackageType(),
		CPEs:    cpes,
		FoundBy: catalogerName,
		Metadata: pkg.BinarySignature{
			Matches: []pkg.ClassifierMatch{
				{
					Classifier: classifier.Class,
					Location:   location,
				},
			},
		},
	}

	if !reflect.DeepEqual(classifier.PURL, emptyPURL) {
		purl := classifier.PURL
		purl.Version = version
		p.PURL = purl.ToString()
	}

	p.SetID()

	return &p
}

func templatedUpdate(providedValue string, matchMetadata map[string]string, defaultValue string) string {
	// if no template provided, just use the value directly
	if providedValue == "" {
		return defaultValue
	}
	// support templated updates
	update, err := expand(providedValue, matchMetadata)
	if err != nil {
		log.Debugf("unable to parse classifier template=%q : %w", providedValue, err)
		return defaultValue
	}
	// only use the template result if it's non-empty
	if update == "" {
		return defaultValue
	}
	return update
}

var placeholder = regexp.MustCompile(`\{\{ ?\.(\w+) ?\}\}`)

// Changed from upstream: expand is used in place of text/template. It fills {{.name}} from values, a
// missing name as "", and refuses any other template syntax.
func expand(tmpl string, values map[string]string) (string, error) {
	if strings.Contains(placeholder.ReplaceAllString(tmpl, ""), "{{") {
		return "", fmt.Errorf("unsupported template syntax")
	}
	return placeholder.ReplaceAllStringFunc(tmpl, func(m string) string {
		return values[placeholder.FindStringSubmatch(m)[1]]
	}), nil
}
