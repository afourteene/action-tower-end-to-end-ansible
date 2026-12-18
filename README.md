# Action Tower End-to-End Ansible Lab

A hands-on DevOps lab that uses:

- Vagrant and VirtualBox to create local virtual machines
- [labtool-cf](https://github.com/afourteene/labtool-cf) to create a Cloudflare Tunnel and DNS records
- GitHub Actions to run automation remotely
- Ansible to connect to the VMs and install Docker

## Architecture

```mermaid
flowchart TD
    A["Local machine"] --> B["Vagrant + VirtualBox VMs"]
    B --> C["labtool-cf / Cloudflare Tunnel"]
    A --> D["GitHub repository_dispatch event"]
    D --> E["GitHub Actions runner"]
    E --> F["cloudflared SSH ProxyCommand"]
    F --> C
    E --> G["Ansible: ping + Docker installation"]
    G --> B
```

## How it works

1. Vagrant creates one or more Ubuntu VMs in VirtualBox.
2. `labtool-cf` creates a Cloudflare Tunnel and DNS records for those VMs.
3. Each VM receives a hostname such as `node1.example.com`.
4. After the VMs are ready, `vagrant/scripts/action.sh` sends a `repository_dispatch` event to GitHub.
5. GitHub Actions starts the deployment workflow.
6. The GitHub runner installs `cloudflared` and Ansible.
7. Ansible connects to the VMs through Cloudflare and performs the configured automation tasks (for now installing docker).
## Project structure

| Path | Description |
| --- | --- |
| `vagrant/VagrantFile-Sample` | Example Vagrant and VirtualBox VM configuration |
| `vagrant/scripts/action.sh` | Sends a GitHub `repository_dispatch` event |
| `.github/workflows/deploy.yml` | Runs the Ansible Docker deployment |
| `ansible/inventory-sample` | Sample Ansible inventory for users |
| `ansible/inventory` | Your local Ansible inventory file |
| `ansible/group_vars/vagrant.yml` | SSH user, key path, and Cloudflare `ProxyCommand` |
| `ansible/roles/default` | Installs Docker and adds the user to the Docker group |
| `lab.yaml` | Local `labtool-cf` tunnel configuration |

## Requirements

- macOS, Linux, or Windows host machine
- Python 3.10+
- Vagrant
- VirtualBox
- An Ubuntu/Debian-compatible Vagrant box
- A domain managed by Cloudflare, for example `example.com`
- GitHub repository with GitHub Actions enabled
- A GitHub Personal Access Token
- `pipx` (recommended for installing `labtool-cf`)

## Clone the project

```bash
git clone https://github.com/afourteene/action-tower-end-to-end-ansible.git
cd action-tower-end-to-end-ansible
```

## Configure Vagrant

Create your local Vagrantfile:

```bash
cd vagrant
cp VagrantFile-Sample Vagrantfile
```

Edit `Vagrantfile` and replace the box name:

```ruby
config.vm.box = "your-vm-image"
```

Create an SSH key pair for the Vagrant VMs:

```bash
mkdir -p ssh-keys
ssh-keygen -t ed25519 -f ssh-keys/id_rsa -C "vagrant-lab"
chmod 600 ssh-keys/id_rsa
```

The public key at `ssh-keys/id_rsa.pub` is copied to the VMs by Vagrant.

## Configure your Ansible inventory

The repository includes an inventory template. Create your own local copy:

```bash
cd ../ansible
cp inventory-sample inventory
```

Edit your local inventory:

```bash
vim inventory
```

Example:

```yaml
vagrant:
  hosts:
    node1:
      ansible_host: node1.example.com

    node2:
      ansible_host: node2.example.com

    node3:
      ansible_host: node3.example.com
```

Keep `inventory-sample` unchanged. Each user should create and edit their own `inventory` file.

> If your inventory contains private hostnames or IP addresses, do not commit it to Git.

## Python virtual environment

Create and activate a Python virtual environment:

```bash
python3 -m venv venv
source venv/bin/activate
```

## Create the Cloudflare Tunnel with labtool-cf

For more information, see the [labtool-cf repository](https://github.com/afourteene/labtool-cf).

Install `labtool-cf`:

```bash
pipx install labtool-cf
```
or:

```bash
pip install -r requirements.txt
```

The package is named `labtool-cf`, but the installed command is `labtool`.

Return to the Vagrant directory:

```bash
cd ../vagrant
```

Install `cloudflared`:

```bash
labtool install
```

Create a local `lab.yaml` template:

```bash
labtool config init --local
```

Edit `lab.yaml`:

```yaml
domain: example.com
tunnel_name: vagrant-lab

nodes:
  - name: node1
    ip: 192.168.56.11

  - name: node2
    ip: 192.168.56.12

  - name: node3
    ip: 192.168.56.13
```

This creates these hostnames:

```text
node1.example.com
node2.example.com
node3.example.com
```

Authorize `labtool` with your Cloudflare account:

```bash
labtool login
```

Create the tunnel, DNS records, and Cloudflare configuration:

```bash
labtool init
```

Start the tunnel:

```bash
labtool up
```

Check tunnel status:

```bash
labtool status
```

Stop the tunnel when you no longer need it:

```bash
labtool down
```

The tunnel forwards SSH traffic like this:

```text
node1.example.com -> ssh://192.168.56.11:22
node2.example.com -> ssh://192.168.56.12:22
node3.example.com -> ssh://192.168.56.13:22
```

## Cloudflare Access

The GitHub Actions runner connects through Cloudflare with:

```bash
cloudflared access ssh --hostname <hostname>
```

Configure Cloudflare Access for your SSH hostnames.

`labtool-cf` creates the Tunnel, DNS records, and `cloudflared` configuration. Cloudflare Access policies must be configured separately.

Because GitHub-hosted runners cannot complete an interactive browser login, use a non-interactive Access method for CI, such as a service-token-based policy.

## Configure the GitHub Actions SSH secret

Open:

```text
GitHub repository -> Settings -> Secrets and variables -> Actions
```

Create this secret:

| Secret name | Value |
| --- | --- |
| `SSH_PRIVATE_KEY` | Contents of `vagrant/ssh-keys/id_rsa` |

Do not commit the private key.

## Create and export a GitHub token

Create a fine-grained Personal Access Token restricted to this repository.

Required repository permission:

```text
Contents: Read and write
```

Export it in your terminal:

```bash
export GITHUB_TOKEN="your-token"
```

Verify that it exists without printing the token:

```bash
test -n "$GITHUB_TOKEN" && echo "GITHUB_TOKEN is set"
```

Your `vagrant/scripts/action.sh` script should use the environment variable:

```bash
-H "Authorization: Bearer ${GITHUB_TOKEN:?Export GITHUB_TOKEN first}"
```

Never save a GitHub token directly inside `action.sh`.

## Run the lab

Start the Vagrant VMs:

```bash
cd vagrant
vagrant up
```

Start the Cloudflare Tunnel:

```bash
labtool up
```

When the VMs and tunnel are ready, trigger GitHub Actions:

```bash
./scripts/action.sh
```

A successful GitHub repository-dispatch request returns HTTP `204`.

Then check:

```text
GitHub repository -> Actions -> vagrant_up
```


## Validate deployment

The deployment workflow checks connectivity before installing Docker:

```bash
ansible -i inventory all -m ping
```

It then runs:

```bash
ansible-playbook -i inventory playbooks/default.yml
```

## Important configuration alignment

Keep these components aligned:

- Vagrant VM names and IP addresses
- `lab.yaml` node names and IP addresses
- `ansible/inventory`
- Cloudflare DNS hostnames
- `.github/workflows/deploy.yml`

For example, if your Vagrantfile creates only `node1`, your `lab.yaml` and Ansible inventory must also contain only `node1`.

## Security notes

- Never commit GitHub tokens, SSH private keys, Cloudflare credentials, or `cert.pem`.
- Store the private SSH key in GitHub Actions Secrets as `SSH_PRIVATE_KEY`.
- Keep `lab.yaml` private if it contains sensitive infrastructure information.
- Use a limited GitHub token that can access only this repository.
- Revoke any token that was accidentally committed.
- Stop the Cloudflare Tunnel with `labtool down` when it is not needed.

## Troubleshooting

| Problem | Check |
| --- | --- |
| `labtool login` fails | Confirm that `example.com` is active in Cloudflare |
| `node1.example.com` does not resolve | Run `labtool init` and check Cloudflare DNS records |
| GitHub returns `401`, `403`, or `404` | Check that `GITHUB_TOKEN` is exported and has Contents write permission |
| GitHub workflow does not start | Confirm that `action.sh` sends the `vagrant_up` event |
| Ansible returns `UNREACHABLE` | Check the inventory hostname, tunnel status, Cloudflare Access policy, and SSH key |
| Cloudflared asks for browser login in GitHub Actions | Configure non-interactive Cloudflare Access authentication |
| A VM cannot connect | Ensure Vagrant, `lab.yaml`, and inventory hostnames match |

## References

- [labtool-cf on PyPI](https://pypi.org/project/labtool-cf/)
- [labtool-cf on GitHub](https://github.com/afourteene/labtool-cf)
- [GitHub Repository Dispatch API](https://docs.github.com/en/rest/repos/repos#create-a-repository-dispatch-event)
- [Cloudflare SSH with client-side cloudflared](https://developers.cloudflare.com/cloudflare-one/networks/connectors/cloudflare-tunnel/use-cases/ssh/ssh-cloudflared-authentication/)d