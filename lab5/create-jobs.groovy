import hudson.plugins.git.BranchSpec
import hudson.plugins.git.GitSCM
import hudson.plugins.git.UserRemoteConfig
import jenkins.model.Jenkins
import org.jenkinsci.plugins.workflow.cps.CpsScmFlowDefinition
import org.jenkinsci.plugins.workflow.job.WorkflowJob

def controller = Jenkins.get()
def repository = 'https://github.com/Iwillfinduo/devops_mipt.git'
def branch = '*/lab5'
def pipelines = [
    'lab5-build': 'lab5/Jenkinsfile.build',
    'lab5-deploy': 'lab5/Jenkinsfile.deploy'
]

pipelines.each { name, scriptPath ->
    def job = controller.getItem(name)
    if (job == null) {
        job = controller.createProject(WorkflowJob, name)
    }
    if (!(job instanceof WorkflowJob)) {
        throw new IllegalStateException("${name} already exists and is not a Pipeline job")
    }

    def remote = new UserRemoteConfig(repository, null, null, null)
    def scm = new GitSCM([remote], [new BranchSpec(branch)], false, [], null, null, [])
    def definition = new CpsScmFlowDefinition(scm, scriptPath)
    definition.setLightweight(true)
    job.setDefinition(definition)
    job.save()
    println "Configured ${job.fullName} from ${scriptPath}"
}
