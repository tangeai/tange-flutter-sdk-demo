package com.tange.sdk.demo

import android.os.Bundle
import android.widget.*
import androidx.appcompat.app.AppCompatActivity
import androidx.core.view.ViewCompat
import androidx.core.view.WindowInsetsCompat
import com.tange.sdk.ad.TangeAds

/** Host configuration only. Saving never initializes or reinitializes an advertising network. */
class AppConfigurationActivity : AppCompatActivity() {
    private lateinit var environment: DemoApiEnvironment
    private lateinit var appId: EditText
    private lateinit var packageNameField: EditText
    private lateinit var host: TextView
    private lateinit var environments: RadioGroup
    private var restoringViews = false

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        title = "应用配置"
        val stored = DemoAppConfigurationStore(this).load()
        environment = savedInstanceState?.getString("environment")?.let(DemoApiEnvironment::fromSaved)
            ?: stored.environment
        val column = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            val padding = (24 * resources.displayMetrics.density).toInt()
            setPadding(padding, padding, padding, padding)
        }
        val scroll = ScrollView(this).apply { addView(column) }
        ViewCompat.setOnApplyWindowInsetsListener(scroll) { view, insets ->
            val bars = insets.getInsets(WindowInsetsCompat.Type.systemBars() or WindowInsetsCompat.Type.displayCutout())
            view.setPadding(bars.left, bars.top, bars.right, bars.bottom)
            insets
        }
        setContentView(scroll)
        fun label(value: String) = TextView(this).also {
            it.text = value; it.setPadding(0, 16, 0, 12); column.addView(it)
        }
        label("‹  应用配置").apply { textSize = 22f; setOnClickListener { finish() } }
        label("平台环境")
        environments = RadioGroup(this).apply {
            orientation = RadioGroup.HORIZONTAL
            addView(RadioButton(this@AppConfigurationActivity).apply { id = R.id.demo_environment_test; text = "测试环境" })
            addView(RadioButton(this@AppConfigurationActivity).apply { id = R.id.demo_environment_production; text = "正式环境" })
            check(if (environment == DemoApiEnvironment.TEST) R.id.demo_environment_test else R.id.demo_environment_production)
        }
        column.addView(environments)
        label("App ID")
        appId = EditText(this).apply {
            id = R.id.demo_app_id; setSingleLine(true)
            setText(savedInstanceState?.getString("app_id") ?: stored.appId)
        }.also(column::addView)
        label("包名")
        packageNameField = EditText(this).apply {
            id = R.id.demo_package_name; setSingleLine(true)
            setText(savedInstanceState?.getString("package_name") ?: stored.packageName)
        }.also(column::addView)
        host = label(environment.openApiHost)
        label("切换环境会填入对应预设，App ID 和包名仍可修改。包名仅用于 SDK 配置请求，不修改安装包标识。保存不会初始化广告；SDK 已初始化时，新配置需退出并重新启动应用后生效。")
        environments.setOnCheckedChangeListener { _, checked ->
            if (restoringViews) return@setOnCheckedChangeListener
            environment = if (checked == R.id.demo_environment_production) DemoApiEnvironment.PRODUCTION else DemoApiEnvironment.TEST
            appId.setText(environment.presetAppId(this))
            packageNameField.setText(DemoAppConfiguration.DEFAULT_PACKAGE_NAME)
            host.text = environment.openApiHost
        }
        column.addView(Button(this).apply {
            id = R.id.demo_save_configuration; text = "保存配置"
            setOnClickListener {
                try {
                    DemoAppConfigurationStore(this@AppConfigurationActivity).save(
                        DemoAppConfiguration(environment, appId.text.toString(), packageNameField.text.toString()))
                    Toast.makeText(this@AppConfigurationActivity,
                        if (TangeAds.isInitialized()) "已保存，请退出并重新启动应用后生效" else "已保存，下次初始化使用新配置",
                        Toast.LENGTH_LONG).show()
                    finish()
                } catch (error: Exception) {
                    Toast.makeText(this@AppConfigurationActivity, error.message, Toast.LENGTH_LONG).show()
                }
            }
        })
        column.addView(Button(this).apply { text = "取消"; setOnClickListener { finish() } })
    }

    override fun onSaveInstanceState(outState: Bundle) {
        outState.putString("environment", environment.name)
        outState.putString("app_id", appId.text.toString())
        outState.putString("package_name", packageNameField.text.toString())
        super.onSaveInstanceState(outState)
    }

    override fun onRestoreInstanceState(savedInstanceState: Bundle) {
        // Restoring individual RadioButtons can otherwise trigger preset changes
        // and overwrite a custom draft. Restore the complete form as one unit.
        restoringViews = true
        try {
            super.onRestoreInstanceState(savedInstanceState)
            environment = DemoApiEnvironment.fromSaved(savedInstanceState.getString("environment"))
            environments.check(if (environment == DemoApiEnvironment.TEST) R.id.demo_environment_test else R.id.demo_environment_production)
            appId.setText(savedInstanceState.getString("app_id"))
            packageNameField.setText(savedInstanceState.getString("package_name"))
            host.text = environment.openApiHost
        } finally { restoringViews = false }
    }
}
