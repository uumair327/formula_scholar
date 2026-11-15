import com.android.build.gradle.AppExtension

val android = project.extensions.getByType(AppExtension::class.java)

android.apply {
    flavorDimensions("flavor-type")

    productFlavors {
        create("uat") {
            dimension = "flavor-type"
            applicationId = "in.umairansari.formaira.uat"
            resValue(type = "string", name = "app_name", value = "Formaira UAT")
        }
        create("prod") {
            dimension = "flavor-type"
            applicationId = "in.umairansari.formaira"
            resValue(type = "string", name = "app_name", value = "Formaira")
        }
    }

    buildFeatures.resValues = true
}